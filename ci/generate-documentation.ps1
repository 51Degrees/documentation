$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $true

Set-StrictMode -Version 3.0
Set-Location "$PSScriptRoot/.."

Write-Host "::group::Installing native dependencies"
sudo apt-get install -y graphviz flex bison
Write-Host "::endgroup::"

Write-Host "::group::Fetching Doxygen"
Invoke-WebRequest 'https://github.com/51Degrees/tools/raw/refs/heads/main/DoxyGen/doxygen-linux.zip' -OutFile 'doxygen.zip'
Expand-Archive 'doxygen.zip' -DestinationPath .
Remove-Item -Force 'doxygen.zip'
$doxygen = "$PWD/doxygen-linux"
chmod +x $doxygen
& $doxygen -v
Write-Host "::endgroup::"

# This has to be done before building docs since docs depend on some of these sources
Write-Host "::group::Cloning API docs"
# We don't care about LFS files
$env:GIT_LFS_SKIP_SMUDGE = 1
# use PR target branch if we're running in a PR, or the current CI branch, or main
$ref = $env:GITHUB_BASE_REF ? $env:GITHUB_BASE_REF : $env:GITHUB_REF_NAME ? $env:GITHUB_REF_NAME : 'main'
# Not every API repository has that branch, rc in particular, so a repository
# without it is cloned at its default branch.
function Get-BranchArgs([string]$repo) {
    $heads = git ls-remote --heads "https://github.com/$env:GITHUB_REPOSITORY_OWNER/$repo.git" $ref
    if ($heads) { return @('-b', $ref) }
    return @()
}
$repoMap = & $PSScriptRoot/apis.ps1
# repos have to be cloned here since they expect documentation repo to be two levels above them
$apis = New-Item -Force -ItemType Directory "apis"
# some repos want documentation at the same level as them, in addition(!) to two levels above
New-Item -ItemType SymbolicLink -Force -Target $PWD -Path $apis/documentation | Out-Null
foreach ($_ in $repoMap.GetEnumerator()) {
    $api, $source = $_.Key, $_.Value
    if ($source -is [hashtable]) {
        # a monorepo is cloned once, for the first of its APIs
        if (!(Test-Path "$apis/$($source.Repo)")) {
            $branch = Get-BranchArgs $source.Repo
            git clone @branch --depth=1 --recurse-submodules --shallow-submodules "https://github.com/$env:GITHUB_REPOSITORY_OWNER/$($source.Repo).git" "$apis/$($source.Repo)"
        }
        continue
    }
    $branch = Get-BranchArgs $api
    git clone @branch --depth=1 --recurse-submodules --shallow-submodules "https://github.com/$env:GITHUB_REPOSITORY_OWNER/$api.git" "$apis/$api"
    if ($source) {
        # clone examples inside their main repo
        $branch = Get-BranchArgs $source
        git clone @branch --depth=1 "https://github.com/$env:GITHUB_REPOSITORY_OWNER/$source.git" "$apis/$api/$source"
    }
}
Write-Host "::endgroup::"

# Runs Doxygen in a folder on its Doxyfile with the option added. Every build
# writes the All pages page, which the home page links.
function Invoke-Doxygen([string]$folder, [string]$option) {
    $options = 'HTML_ALL_PAGES = YES', $option
    Push-Location $folder
    try {
        Set-Content "Doxyfile.allpages" ((Get-Content -Raw "Doxyfile") + "`n$($options -join "`n")`n")
        & $doxygen "Doxyfile.allpages"
    } finally {
        Remove-Item -Force -ErrorAction SilentlyContinue "Doxyfile.allpages"
        Pop-Location
    }
}

# The folder holding an API's Doxyfile.
function Get-DocsFolder([string]$api, $source) {
    if ($source -is [hashtable]) { return "$apis/$($source.Repo)/$($source.Docs)" }
    return "$apis/$api/docs"
}

# The home page links each API's main page and its All pages page, which
# links every page of the API that search engines index. The list is written
# into the home page's source from apis.ps1, naming each API by its
# PROJECT_BRIEF without "51Degrees" in front.
Write-Host "::group::Listing the APIs on the home page"
$apiList = foreach ($_ in $repoMap.GetEnumerator()) {
    $api = $_.Key
    $brief = Select-String -Path "$(Get-DocsFolder $api $_.Value)/Doxyfile" `
        -Pattern '^PROJECT_BRIEF\s*=\s*"?(.*?)"?\s*$' | Select-Object -First 1
    $name = $brief ? ($brief.Matches[0].Groups[1].Value -replace '^51Degrees ', '') : ''
    if (!$name) { $name = $api }
    "- [$name](/documentation/apis/$api/index.html), [all pages](/documentation/apis/$api/allpages.html)"
}
$mainPage = "src/main.md"
$placeholder = '<!-- The build lists the APIs here. -->'
$text = Get-Content -Raw $mainPage
if (!$text.Contains($placeholder)) { throw "$mainPage has no '$placeholder' line." }
Set-Content -Path $mainPage -Value $text.Replace($placeholder, ($apiList -join "`n")) -NoNewline
Write-Host "::endgroup::"

Write-Host "::group::Generating docs"
# A page that mostly links to other pages is kept out of search.
Invoke-Doxygen "docs" 'HTML_NOINDEX_LINK_PAGES = YES'
$version = (Get-ChildItem -Directory -Filter '4.*')[0].Name
Write-Host "::endgroup::"

Write-Host "Generating API docs"
foreach ($_ in $repoMap.GetEnumerator()) {
    $api, $source = $_.Key, $_.Value
    if ($source -is [hashtable]) {
        # a monorepo's Doxyfile writes its output next to itself
        $docs = "$apis/$($source.Repo)/$($source.Docs)"
        $output = "$docs/$version"
        Write-Host "::group::Generating $api docs from $($source.Repo)/$($source.Docs)"
    } else {
        $docs = "$apis/$api/docs"
        $output = "$apis/$api/$version"
        Write-Host "::group::Generating $api docs$($source ? " with examples ($source)" : $null)"
    }
    # An API's short pages are kept out of search, whether they describe code
    # or come from a \page or a Markdown file.
    Invoke-Doxygen $docs 'HTML_NOINDEX_THIN_PAGES = YES'
    $dest = New-Item -Force -ItemType Directory "$version/apis/$api"
    Move-Item $output/* $dest
    Write-Host "::endgroup::"
}

Write-Host "::group::Checking out gh-pages"
git fetch --force --depth 2 origin gh-pages:gh-pages
git worktree add gh-pages # check out gh-pages as a worktree
Remove-Item -Recurse -Force -ErrorAction SilentlyContinue gh-pages/$version
Move-Item $version gh-pages/$version
Write-Host "::endgroup::"

if (!(Test-Path "gh-pages/.nojekyll")) {
    '' > "gh-pages/.nojekyll"
}

# Mirror the current version's HTML at the unversioned path so links
# like /documentation/_foo.html resolve directly without redirecting.
# Each mirror gets <base href="/documentation/<version>/"> so relative
# asset and nav refs still resolve into the versioned tree, and a
# canonical link to the unversioned form on 51degrees.com so search
# engines index that address.
#
# The hreflang="en-US" alternate is emitted only on the unversioned
# mirror, never on the versioned source. The versioned URL canonicals
# at a different URL (the unversioned one), so emitting a hreflang
# anchor at that different URL from the versioned page is the cross-
# URL mismatch Semrush flags as a hreflang conflict (rule 24) or an
# incorrect hreflang link (rule 25). The mirror is self-canonical, so
# it carries the locale signal cleanly.
#
# A .mirror-manifest at the gh-pages root records what we wrote so the
# next run (after a version bump or a Doxygen page rename) cleans up
# stale mirrors before recreating fresh ones.
Write-Host "::group::Mirroring current-version HTML to unversioned root"
$manifestPath = "gh-pages/.mirror-manifest"
if (Test-Path $manifestPath) {
    Get-Content $manifestPath | Where-Object { $_ } | ForEach-Object {
        Remove-Item -Force -ErrorAction SilentlyContinue (Join-Path "gh-pages" $_)
    }
}
$srcRoot = (Resolve-Path "gh-pages/$version").Path
$baseTag = "<base href=`"/documentation/$version/`">"
# The documentation is indexed on 51degrees.com. The same pages are also
# served from 51degrees.github.io and from previews, so every canonical
# and hreflang link names the full 51degrees.com address.
$siteUrl = "https://51degrees.com"
# A page that two APIs build from the same source, such as the shared code
# both C/C++ APIs document, carries a canonical to one API's copy, so that
# search engines index it once. Each entry names the API whose copies point
# elsewhere and the API they point at. A copy points there only when its
# text is the same in both, leaving out the head, the navigation, the
# project's name and brief, and the source listings' hover tooltips,
# because a canonical must name a page with the same content (RFC 6596
# section 3).
$sharedApiPages = @(
    @{ From = 'apis/device-detection-cxx'; To = 'apis/ip-intelligence-cxx' }
)
function Get-SharedPageText([string]$Html) {
    $text = $Html -replace '(?is)<head>.*?</head>|<script.*?</script>|<style.*?</style>', ' '
    $text = $text -replace '(?is)<div id="(projectname|projectbrief|titlearea|main-nav|nav-sync|side-nav|nav-tree|nav-path)".*?</div>', ' '
    $text = $text -replace '(?is)<div class="ttc".*?</div>\s*</div>', ' '
    $text = $text -replace '<[^>]+>', ' '
    return ($text -replace '\s+', ' ').Trim()
}
$canonicalTargets = @{}
foreach ($shared in $sharedApiPages) {
    $fromDir = Join-Path "gh-pages/$version" $shared.From
    $toDir = Join-Path "gh-pages/$version" $shared.To
    if (!(Test-Path $fromDir) -or !(Test-Path $toDir)) {
        continue
    }
    Get-ChildItem -File -Filter "*.html" -Path $fromDir | ForEach-Object {
        $copy = Join-Path $toDir $_.Name
        if ((Test-Path $copy) -and
            (Get-SharedPageText (Get-Content -Raw $_.FullName)) -ceq
            (Get-SharedPageText (Get-Content -Raw $copy))) {
            $canonicalTargets["$($shared.From)/$($_.Name)"] = "$($shared.To)/$($_.Name)"
        }
    }
}
Write-Host "$($canonicalTargets.Count) pages carry a canonical to another API's copy of the same page."

$mirrored = [System.Collections.Generic.List[string]]::new()
$canonicalsAdded = 0
$hreflangsAdded = 0
Get-ChildItem -Recurse -File -Filter "*.html" -Path "gh-pages/$version" | ForEach-Object {
    $rel = $_.FullName.Substring($srcRoot.Length + 1) -replace '\\', '/'
    $dest = Join-Path "gh-pages" $rel
    New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
    $content = Get-Content $_.FullName -Raw

    # Canonical pointing at the unversioned URL on 51degrees.com, or at the
    # other API's copy for a page in $canonicalTargets. Both the versioned
    # source and the unversioned mirror canonicalise here, so search
    # engines consolidate on that address whichever host served the page.
    $canonicalRel = if ($canonicalTargets.ContainsKey($rel)) { $canonicalTargets[$rel] } else { $rel }
    $canonicalTag = "<link rel=`"canonical`" href=`"$siteUrl/documentation/$canonicalRel`">"

    # hreflang alternate sharing the canonical's href, in en-US like the
    # rest of 51degrees.com.
    $hreflangTag = "<link rel=`"alternate`" hreflang=`"en-US`" href=`"$siteUrl/documentation/$rel`" />"

    # Add the canonical to the versioned source in place, as Doxygen pages
    # ship none, and give a root-relative canonical from a page template
    # the full address.
    if ($content -notmatch '<link\s+rel=["'']?canonical') {
        $content = $content -replace '(<head[^>]*>)', "`$1`n  $canonicalTag"
        Set-Content -Path $_.FullName -Value $content -NoNewline
        $canonicalsAdded++
    }
    elseif ($content -match '<link\s+rel="canonical"\s+href="/') {
        $content = $content -replace '(<link\s+rel="canonical"\s+href=")/', "`$1$siteUrl/"
        Set-Content -Path $_.FullName -Value $content -NoNewline
    }

    # Mirror copy under the unversioned root. The mirror adds <base>
    # so relative refs into versioned assets still resolve, and the
    # canonical is carried over from the in-place update above (or
    # from the doxygen template for the rare file that already had
    # a self-canonical).
    if ($content -notmatch '<base\s') {
        $content = $content -replace '(<head[^>]*>)', "`$1`n  $baseTag"
    }

    # Inject the hreflang alternate into the mirror only, and only when
    # the existing canonical on this page points at the mirror's own
    # URL. Two conditions have to hold:
    #   * The page does not already carry an hreflang (idempotent on
    #     re-runs and safe against a future template change that ships
    #     one).
    #   * The canonical href equals $siteUrl/documentation/$rel (i.e.
    #     the mirror's URL). Pages whose canonical points elsewhere -- e.g.
    #     api-repo doxygen pages whose own template sets a different
    #     consolidation target -- are not self-canonical and so must
    #     not declare a hreflang anchor at a URL different from their
    #     own.
    $mirrorUrl = "$siteUrl/documentation/$rel"
    $existingCanonical = $null
    $canonicalMatch = [regex]::Match($content, '<link\s+rel="canonical"\s+href="([^"]+)"')
    if ($canonicalMatch.Success) {
        $existingCanonical = $canonicalMatch.Groups[1].Value
    }
    if ($existingCanonical -eq $mirrorUrl -and
        $content -notmatch '<link\s+rel=["'']?alternate["'']?\s+hreflang=') {
        $content = $content -replace '(<link\s+rel="canonical"\s+href="[^"]*">)', "`$1`n  $hreflangTag"
        $hreflangsAdded++
    }

    Set-Content -Path $dest -Value $content -NoNewline
    $mirrored.Add($rel)
}

# Mirror image assets to the unversioned root as well. The HTML mirror above
# relies on <base href="/documentation/$version/"> so relative asset references
# resolve back into the versioned tree, but a downstream host (the 51degrees.com
# reverse proxy) does not always preserve <base>. Doxygen references content
# images and SVG graphs by basename (e.g. diagrams embedded as
# <object data="...svg">), so without the base they resolve to the unversioned
# root and 404 -- the proxy then serves an HTML fallback, which the browser
# cannot render as an image, so the diagram shows blank. Copy the image assets
# up so the mirrored pages are self-contained regardless of <base>. Skip any
# that already exist at the root (global theme/doxygen assets are placed there
# separately) and record what we add so the stale-mirror cleanup at the top of
# this step removes them on the next run.
$assetExtensions = '.svg', '.png', '.jpg', '.jpeg', '.gif', '.webp', '.ico'
$assetsCopied = 0
Get-ChildItem -Recurse -File -Path "gh-pages/$version" |
    Where-Object { $assetExtensions -contains $_.Extension.ToLowerInvariant() } |
    ForEach-Object {
        $rel = $_.FullName.Substring($srcRoot.Length + 1) -replace '\\', '/'
        $dest = Join-Path "gh-pages" $rel
        if (-not (Test-Path $dest)) {
            New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
            Copy-Item -Force $_.FullName $dest
            $mirrored.Add($rel)
            $assetsCopied++
        }
    }
Set-Content -Path $manifestPath -Value ($mirrored -join "`n")
Write-Host "Mirrored $($mirrored.Count - $assetsCopied) HTML files and $assetsCopied image assets to gh-pages root, added canonical to $canonicalsAdded versioned files, added hreflang to $hreflangsAdded versioned files."
Write-Host "::endgroup::"

# Earlier versions stay published for readers on older releases, but are
# kept out of search so results lead to the current version. The preview
# folder is a leftover copy of the documentation and is kept out too. Only
# pages with no robots meta tag are changed, so the step can run on every
# build.
Write-Host "::group::Marking earlier versions noindex"
$noindexTag = '<meta name="robots" content="noindex">'
$headTag = [regex]'(<head(\s[^>]*)?>)'
$noindexAdded = 0
Get-ChildItem -Directory -Path gh-pages |
    Where-Object { ($_.Name -match '^\d+\.\d+$' -and $_.Name -ne $version) -or $_.Name -eq 'preview' } |
    ForEach-Object {
        Get-ChildItem -Recurse -File -Filter "*.html" -Path $_.FullName | ForEach-Object {
            $content = Get-Content $_.FullName -Raw
            if ($content -notmatch '<meta\s+name=["'']?robots' -and $headTag.IsMatch($content)) {
                $content = $headTag.Replace($content, "`$1`n  $noindexTag", 1)
                Set-Content -Path $_.FullName -Value $content -NoNewline
                $noindexAdded++
            }
        }
    }
Write-Host "Added noindex to $noindexAdded pages of earlier versions and the preview folder."
Write-Host "::endgroup::"

# Remove unused CSS selectors from the design-system stylesheet, scanning
# the HTML Doxygen actually generated for this version. docs-main.css is
# the full 51Degrees design system, but a /documentation/* page uses only
# the chrome subset (header/footer/search/sidenav defined in the doxygen
# templates) plus whatever the body markup references, so this drops the
# unused remainder (configurator, demo and marketing components), as the
# website's own PurgeCSS pass does for its pages. Runs
# before the minify step below so csso minifies the already-purged
# docs-main.css into docs-main.min.css. npm ci here installs the tooling
# (purgecss, terser, csso) once for both this step and the minify step.
Write-Host "::group::Removing unused CSS from docs-main.css"
Push-Location ci
try { npm ci --omit=dev=false --no-audit --no-fund } finally { Pop-Location }
node ci/purge-docs-css.js "gh-pages/$version"
Write-Host "::endgroup::"

# Minify the purged docs-main.css and the Doxygen-emitted JS (jquery.js,
# navtree.js, dynsections.js, search51.js, examplegrabber.js,
# testedversionsgrabber.js, ...), then rewrite <script src="*.js"> and
# <link href="*.css"> in every generated page to load the *.min.* sibling.
# Clears the Semrush rule 135 ("unminified JavaScript and CSS files")
# findings on every /documentation/* page on 51degrees.com. node_modules is
# already installed by the purge step above.
Write-Host "::group::Minifying Doxygen-emitted JS and CSS"
node ci/minify-docs-assets.js gh-pages
Write-Host "::endgroup::"

# Scan the generated HTML for content-quality problems before it is
# published. The documentation has none, so -FailOnFinding breaks the
# build on the first one.
Write-Host "::group::Validating generated HTML"
& "$PSScriptRoot/validate-html.ps1" -Path "gh-pages/$version" -FailOnFinding
Write-Host "::endgroup::"
