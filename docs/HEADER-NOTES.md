# `header.html` design notes

Background for the non-obvious shapes in `header.html`. Kept in a sibling
file rather than as HTML comments inside the template so the rationale
doesn't ship into every rendered page.

## Why the brand block is a `<div class="c-brand">` not an `<h1 class="c-brand">`

Every Doxygen-generated page also emits its own page-level `<h1>`
(commonly `<h1 class="g-docs__section-heading">` from the standard
layout). When the masthead brand was also wrapped in `<h1>`, every
rendered page carried two `<h1>` tags.

The Semrush audit of 51degrees.com on 2026-05-22 flagged 220 pages in
`/documentation/*` and 4 in `/device-detection-java/*` as "Multiple h1
tags" purely from this template (Semrush issue 104). Because the
documentation repo's `header.html` is the `HTML_HEADER` for every API
repo's Doxyfile (`HTML_HEADER = ../../documentation/docs/header.html`),
the bad shape multiplied across every public Doxygen page.

The brand element wraps a logo image. It is decorative, not the page
heading, so demoting it to a `<div>` is semantically more accurate.
`role="banner"` keeps the masthead landmark for assistive tech, and
the CSS targets the class (`c-brand`), not the element, so the visual
rendering is unchanged.

## Why the meta description is conditional on `PROJECT_BRIEF`

The Semrush audit flagged 754 `/documentation/*` pages and 564
`/device-detection-java/*` pages with "Missing meta description"
(Semrush issue 106). Doxygen does not emit `<meta name="description">`
by default; the template now synthesises one from Doxygen's
substitutions:

- When `PROJECT_BRIEF` is set (the common case for API repos):
  `<meta name="description"
    content="$pagetitle - 51Degrees documentation."/>`. `$pagetitle`
  already names the API, and it differs between pages that share a
  `$title`, such as the Rust API's several `lib.rs` files, so their
  descriptions differ too.
- When only `PROJECT_NAME` is set (this repository's own pages):
  `<meta name="description"
    content="$title - 51Degrees documentation."/>`
  The project name is left out because this repository's name, "51Degrees
  API Documentation", already ends in "Documentation", and naming it gave
  every page "documentation documentation".
- When neither is set: nothing is emitted (better than misleading
  boilerplate).

`$title` is Doxygen's per-page title substitution (the same value
already interpolated into `<title>` below), so each page gets its own
description rather than a project-wide blurb.

## Why every title is the page's short name, the API, then " | 51Degrees"

Every page has the title `$pagetitle | 51Degrees`. `$pagetitle` is a
marker that the 51Degrees build of Doxygen, in the tools repository, adds. When a Doxyfile has no
PROJECT_BRIEF, as this repository's own does not, it is the same as
`$title`, so those pages keep titles such as "Pipeline | 51Degrees".

In an API's build, a class, namespace or file page gives its name without
the scope or path in front of it, its kind and the API, for example
"MissingPropertyResult Class | Pipeline for .NET | 51Degrees". The API is
the PROJECT_BRIEF without its leading "51Degrees". Other pages give their
title and the API, unless the title names the API already, as each API's
main page does. Two pages that would have the same title take their full
title instead, and then their path. The page heading keeps the full name,
so developers read what they read before.

The Semrush audit of 51degrees.com on 26 December 2026 reached every API
tree. It found 837 indexable API reference pages with a title over 70
characters, the namespace making most of the length, and it compares
titles ignoring case, so "FiftyOne.Pipeline.Core.Configuration.PipelineOptions"
in .NET and "fiftyone.pipeline.core.configuration.PipelineOptions" in Java
counted as one title. Naming the API keeps the titles apart across the
APIs, and leaving out the scope keeps most of them within 70 characters.

Google sets no length limit on a title and asks for distinct ones. Its
[title link guidance](https://developers.google.com/search/docs/appearance/title-link)
says "there's no limit on how long a `<title>` element can be", and "It's
important to have distinct text that describes the content of the page in
the `<title>` element for each page on your site."

`HIDE_SCOPE_NAMES` is not used for this, because it changes the page as
developers read it, and classes that differ only in their namespace would
then share a heading.

## Why the stylesheets come before the scripts and the inline `<style>` block

The doxygen template used to emit `tabs.css` first, then every script
(`jquery.js`, `dynsections.js`, `examplegrabber.js`,
`testedversionsgrabber.js`, `search51.js`, the `$treeview` expansion of
`resize.js` + `navtreedata.js` + `navtree.js` + inline `initResizable`),
and only then the main `$stylesheet` (`docs-main.css`). The render-
blocking scripts in the middle delayed the docs stylesheet by a full
network round trip, so the page painted with only `tabs.css` applied
and re-flowed once `docs-main.css` arrived.

Reordering so all stylesheets (`tabs.css`, `$stylesheet`,
`$extrastylesheet`) precede the scripts lets the browser preload-scan
and request the docs stylesheet in parallel with `tabs.css`, and the
scripts then block on a stylesheet that is already in flight or done.

The inline `<style>` block reserves two layout boxes ahead of asset
arrival to keep Cumulative Layout Shift near zero:

- `.c-brand__image { aspect-ratio: 360/67 }` matches the natural
  dimensions of `https://51degrees.com/img/logo.png`, the brand logo the
  masthead `<img>` now references directly (see the masthead section
  below). The `<img>` element
  also gets matching `width="360" height="67"` attributes for browsers
  that honour the attribute-derived aspect ratio rather than the CSS
  one. Without the reservation the masthead first paints with a zero-
  height image box and snaps down ~35 px when the bytes arrive.
- `.c-sidenav { min-height: 600px }` at viewports below 993px keeps
  the sidenav placeholder tall enough that `navtree.js` filling in the
  tree does not push the main content downwards. Above 993px
  `docs-main.css` already pins `.c-sidenav` to `position: fixed`, so
  no reservation is needed there.

Both rules are inlined into every page rather than added to
`docs-main.css` so they take effect on first paint, before the
external stylesheet finishes loading. The CSS is hand-minified to a
single line to keep the per-page byte cost minimal (the rationale
lives here, not in the template, per the next section).

## Why hreflang lives in the CI script, not the template

The single hreflang declaration emitted on doxygen pages is
`<link rel="alternate" hreflang="en-US" .../>`, matching the rest of
51degrees.com (single-locale site; no x-default, no other locale).

It is injected by `ci/generate-documentation.ps1` after the canonical
so both declarations share the same `/documentation/<rel>` href and
stay adjacent in `<head>`. The template cannot construct that root-
relative URL by itself (doxygen's `$relpath^` substitution is relative
to the page being rendered, not to `/documentation/`), so doing it in
the script is the only way to keep canonical and hreflang in agreement.

The hreflang is emitted only on the unversioned mirror, never on the
versioned source: the versioned source canonicals at a different URL
(the unversioned one), so emitting a hreflang anchor at that different
URL from the versioned page is the cross-URL mismatch Semrush flags as
a hreflang conflict (rule 24) or an incorrect hreflang link (rule 25).
The mirror is self-canonical, so it carries the locale signal cleanly.
The mirror loop also gates the injection on the existing canonical href
matching the mirror's own URL, so api-repo pages whose template sets a
different consolidation target stay unmodified.

## Why heading rebalancing lives in a CI script, not the template

Doxygen ships the page title at `<h2 class="g-docs__page-title">`
and every section heading at `<h1 class="g-docs__section-heading">`,
and also converts top-level markdown `# Section Title` lines to
plain `<h1>` with no recognisable class. Each rendered page therefore
carries N+1 `<h1>` tags and no `<h1>` for the actual page title,
which Semrush rule 104 ("Multiple H1 tags") flags.

`ci/rebalance-doc-headings.ps1` runs over the gh-pages tree after
the mirror loop and rewrites three things by regex:

1. Promote the page-title `<h2>` to `<h1>` by class.
2. Demote every section-heading `<h1>` to `<h2>` by class.
3. Demote any remaining body-level `<h1>` to `<h2>` (the
   class-less ones doxygen emits for markdown section titles).
   The page-title `<h1>` from pass 1 is preserved because it
   carries `class="g-docs__page-title"`.

Doing this in CI rather than patching the template lets the same
rule apply uniformly across every API repo's doxygen output without
needing each one to re-pull a template change.

## Why `<html>` carries `lang="en"` and the masthead points at the website

Two shapes are set directly in the template so DoxyGen emits them on
every page (this header is the shared `HTML_HEADER` for every API repo's
Doxyfile, so one change covers them all), removing the need for the
51degrees.com reverse proxy to patch the rendered HTML at request time:

- `<html ... lang="en">`. DoxyGen omits `lang`; declaring it once here
  gives every page the document-language signal screen readers and
  search engines expect. The proxy used to inject this per request.

- The masthead links to the website and uses the shared brand logo:
  `<a href="https://51degrees.com/">` wrapping
  `<img src="https://51degrees.com/img/logo.png">`. The URLs are
  absolute (not `$projecturl` / `$relpath^$projectlogo`) so they resolve
  identically whether the page is served through the site or directly
  from gh-pages, and the logo request doubles as the analytics pixel
  when served from 51degrees.com. The proxy used to swap the logo and
  rewrite the home link per request. DoxyGen's own "Main Page" nav links
  stay relative, so in-docs navigation still points at the docs index
  rather than the marketing home.

Canonical, hreflang and the page-title/heading rebalancing stay in CI
(see the sections above) because the template cannot construct those
from DoxyGen substitutions; eliminating the proxy's remaining canonical
/ hreflang / title rewrites needs a feature in the custom 51Degrees
DoxyGen build, not a template change.

## Why `<main>` starts with a `<div>` that nothing here closes

After the header, Doxygen writes `</div><!-- top -->`. It closes a
`<div id="top">` that its own default header opens around the title area and
the navigation. In this template the title area closes itself before
`<main>`, so the end tag needs a `<div>` inside `<main>` to close. Without
one, a browser closes `<main>` and `l-index__content` there, and every page's
content ends up outside `<main>`.

The `<div>` has no `id="top"`, because Doxygen's `navtree.js` measures the
element with that id as the page header, and its stylesheet hides it in print.
The masthead here is laid out by `docs-main.css` alone.

## Why the search box starts hidden

The search box hands the visitor's question to the 51degrees.com assistant,
which answers on the site's `/search-results` page. The assistant is not
available to every visitor, and the documentation is also published at
https://51degrees.github.io/documentation/, where there is no assistant at
all. So `header.html` emits the box with the `hidden` attribute, and
`search51.js` removes the attribute only when `GET /api/v1/sid/status`
answers with `ready: true`. A failed request, a response that is not OK, or
no answer within 4 seconds leaves the box hidden, which is what happens on
GitHub Pages.

The status depends on the 51Degrees cloud's view of the visitor. On
51degrees.com the site adds its analytics script, marked
`data-fiftyone-analytics`, to the documentation pages it serves, so the search
script waits for that script's `fodscriptsran` event, or 12 seconds, before it
asks.

The pattern library styles `.g-search[hidden]` with `visibility: hidden`
rather than leaving it to the browser's `display: none`. The box keeps its
space in the header whether it is shown or not, so the header never changes
size or moves the brand when the box appears.

Pressing Enter with a question of at least 3 characters stores the question
in `sessionStorage` under `sidTypedQuestion` and opens
`/search-results?query=<question>`. The chat page sends a question by itself
only when it finds that key, so a crawler following the address never starts
a conversation. The form also names `/search-results` as its action, so a
browser still running an older copy of the script lands on the chat page with
the question in its box, ready for the visitor to send.

## Why these notes are not inline comments

A prior version had this rationale as `<!-- ... -->` blocks inside
`header.html`. Doxygen copies HTML comments verbatim into every
rendered page, so two long explanatory blocks added ~1.5 KB per page
to roughly 5,500 generated pages: about 8 MB of bandwidth on every
full crawl, plus the per-visitor cost. Tracked in
[#141](https://github.com/51Degrees/documentation/issues/141).

Keep new design notes in this file; only put pointers in the template.
