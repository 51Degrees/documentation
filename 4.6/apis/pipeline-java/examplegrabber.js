var DOC_URL_BASE = 'documentation/';

/**
 * Get the documentation version from the URL.
 * @return the version string e.g. '4.0'.
 */
function getVersion() {
    var url = document.URL;
    return url.substring(url.indexOf(DOC_URL_BASE) + DOC_URL_BASE.length).split('/')[0];
}

/**
 * Update all the links in the example as they are relative.
 * @param project the repository name which the example came from
 * e.g. 'device-detection-cxx'.
 */
function updateLinks(project, divId) {
    var base = DOC_URL_BASE.split('/')[0];
    var as = $('#' + divId + ' a');
    for (i = 0; i < as.length; i++) {
        var href = as[i].getAttribute('href');
        if (href && !href.startsWith('http') && !href.startsWith('#') && !href.includes('/')) {
            // This is a relative link (e.g. "namespace_fifty_one_1_1_device_detection.html")
            // Convert it to point to the correct project API directory
            as[i].href = 'apis/' + project + '/' + href;
        }
    }
}

function addLink(url, divId) {
    var div = $('#' + divId);
    var link = "<div id=\"grabbed-example-link\" style=\"text-align:right;\"><a href=\"" + url + "\" class=\"b-link--dotted\">Go to original page...</a></div>";
    div.html(link + div.html());
}

// The language the visitor last chose in any snippet group. It is kept for
// the visit in sessionStorage, never in a cookie, so every group on this page
// and on the next page opened shows it.
var SNIPPET_LANGUAGE_KEY = 'snippetLanguage';

function readSnippetLanguage() {
    try {
        return window.sessionStorage.getItem(SNIPPET_LANGUAGE_KEY);
    } catch (e) {
        return null;
    }
}

function writeSnippetLanguage(language) {
    try {
        window.sessionStorage.setItem(SNIPPET_LANGUAGE_KEY, language);
    } catch (e) {
        // Storage can be blocked. The choice then lasts only for this page.
    }
}

// Snippet ids that name the same language as another id some pages use.
var SAME_LANGUAGE = {
    'cpp': 'cxx',
    'aspnet': 'aspdotnet',
    'aspnetcore': 'aspdotnetcore'
};

// The language of an example tab, by its label. A label such as
// "Node.js - Polling Interval" is another example in the language before
// " - ", except for the ASP.NET ones, which snippet tabs give ids of their own.
var LABEL_LANGUAGE = {
    'C': 'c',
    'C++': 'cxx',
    'C/C++': 'cxx',
    'C#': 'dotnet',
    '.NET': 'dotnet',
    'C# - ASP.NET Core': 'aspdotnetcore',
    'C# - ASP.NET Framework': 'aspdotnet',
    'Java Servlet': 'javaservlet',
    'Node.js': 'node',
    'Node': 'node'
};

// The address of an example's own page, which an example tab links to,
// relative to the page or with a path in front.
var EXAMPLE_ADDRESS = /(?:^|\/)apis\/([^\/]+)\/([^\/]+)-example\.html$/;

/**
 * Get the example a tab shows. An example tab is a link to the example's
 * own page, so the address names the example. On a page built with button
 * tabs, the grabExample call in the onclick names it.
 * @param btn the tab
 * @return the project and the name of the example, or null
 */
function getTabExample(btn) {
    var match = EXAMPLE_ADDRESS.exec(btn.getAttribute('href') || '') ||
        /grabExample\(\s*this\s*,\s*'([^']+)'\s*,\s*'([^']+)'/.exec(btn.getAttribute('onclick') || '');
    return match ? { project: match[1], name: match[2] } : null;
}

/**
 * Get the example tab that is a link, from the element an event came from.
 * @param target the element the event came from
 * @return the tab, or null if the element is not in an example tab
 */
function getLinkTab(target) {
    var tab = target && target.closest ? target.closest('a.b-btn--tab') : null;
    return tab !== null && getTabExample(tab) !== null ? tab : null;
}

/**
 * True if the visitor held a key that changes what a click or a key press
 * does, such as the one that opens a link in a new tab.
 * @param event the click or key press
 */
function hasModifier(event) {
    return event.ctrlKey || event.metaKey || event.shiftKey || event.altKey;
}

// A click on an example tab shows the example in place, and the link is not
// followed. Enter on the tab arrives here as a click. A click with a modifier
// key or another mouse button follows the link to the example's own page, and
// so does every click when this script does not run.
document.addEventListener('click', function(event) {
    var tab = getLinkTab(event.target);
    if (tab === null || event.button !== 0 || hasModifier(event)) {
        return;
    }
    event.preventDefault();
    chooseTab(tab);
});

// Space chooses an example tab, as it does a tab that is a button.
document.addEventListener('keydown', function(event) {
    var tab = getLinkTab(event.target);
    if (tab === null || hasModifier(event) ||
        (event.key !== ' ' && event.key !== 'Spacebar')) {
        return;
    }
    event.preventDefault();
    chooseTab(tab);
});

/**
 * Give every example tab that is a link the role of a button, which is how
 * it behaves once this script runs, so assistive technology announces it as
 * it announces the tabs that are buttons.
 */
function markLinkTabs() {
    var tabs = document.querySelectorAll('.c-tabgroup a.b-btn--tab');
    for (var i = 0; i < tabs.length; i++) {
        if (getTabExample(tabs[i]) !== null) {
            tabs[i].setAttribute('role', 'button');
        }
    }
}

/**
 * Get the language a tab shows. A snippet tab has it in its data-lang
 * attribute, or in the showSnippet call in its onclick on a page built
 * before that attribute was added. An example tab has it in its label.
 * @param btn the tab button
 * @return the language e.g. 'php', or null if the button is not a tab of
 * either kind
 */
function getTabLanguage(btn) {
    var language = btn.getAttribute('data-lang');
    if (!language) {
        var match = /showSnippet\(\s*this\s*,\s*'([^']+)'/.exec(btn.getAttribute('onclick') || '');
        language = match ? match[1] : null;
    }
    if (language) {
        return SAME_LANGUAGE[language] || language;
    }
    if (getTabExample(btn) === null) {
        return null;
    }
    var label = btn.textContent.trim();
    var name = label.split(' - ')[0];
    return LABEL_LANGUAGE[label] || LABEL_LANGUAGE[name] || name.toLowerCase();
}

/**
 * Show one language in every tab group on the page. A group without that
 * language shows its first tab. The tab highlighted is always the one whose
 * text or example is shown, and the "Select a language" text is never shown.
 * @param language the language to show, or null for the first tab of each
 * @param chosen optional, the tab the visitor chose, which its own group
 * shows even where an earlier tab has the same language
 */
function showLanguage(language, chosen) {
    showingLanguage = true;
    try {
        showGroups(language, chosen);
    } finally {
        showingLanguage = false;
    }
}

// True while showLanguage grabs the examples of the tabs it shows.
var showingLanguage = false;

function showGroups(language, chosen) {
    var groups = document.querySelectorAll('.c-tabgroup');
    for (var i = 0; i < groups.length; i++) {
        var group = groups[i];
        // Only the tabs and texts of this group, not those of a group
        // inside one of its texts.
        var tabs = Array.prototype.filter.call(
            group.querySelectorAll('.b-btn--tab'),
            function(t) { return t.closest('.c-tabgroup') === group && getTabLanguage(t) !== null; });
        var texts = Array.prototype.filter.call(
            group.querySelectorAll('.c-tabgroup__main'),
            function(t) { return t.parentElement.closest('.c-tabgroup') === group; });
        if (tabs.length === 0) {
            continue;
        }
        var shown = tabs.indexOf(chosen) >= 0 ? chosen : null;
        for (var j = 0; j < tabs.length && shown === null; j++) {
            if (getTabLanguage(tabs[j]) === language) {
                shown = tabs[j];
            }
        }
        shown = shown || tabs[0];
        for (var j = 0; j < tabs.length; j++) {
            tabs[j].classList.toggle('b-btn--tab--is-active', tabs[j] === shown);
        }
        // An example tab shows the grabbed example, which has no data-lang,
        // and a snippet tab shows the text with its language.
        var example = getTabExample(shown);
        var shownLanguage = example === null ? shown.getAttribute('data-lang') ||
            /showSnippet\(\s*this\s*,\s*'([^']+)'/.exec(shown.getAttribute('onclick'))[1] : null;
        for (var j = 0; j < texts.length; j++) {
            texts[j].style.display =
                texts[j].getAttribute('data-lang') === shownLanguage ? 'block' : 'none';
        }
        if (example !== null) {
            grabExample(shown, example.project, example.name);
        }
    }
}

/**
 * Choose the language of a tab, for every group on this page and for the
 * rest of the visit.
 * @param caller the tab button
 */
function chooseTab(caller) {
    var language = getTabLanguage(caller);
    writeSnippetLanguage(language);
    showLanguage(language, caller);
}

$(document).ready(function() {
    markLinkTabs();
    showLanguage(readSnippetLanguage());
});

/**
 * Grab the example from the target language project, parse, and place in
 * the 'grabbed-example' div.
 * @param caller the tab the example belongs to.
 * @param project the repository name to get the example from
 * e.g. 'device-detection-cxx'.
 * @param name the name of the example to get e.g. '_hash_2_getting_started_8cpp'.
 */
function grabExample(caller, project, name) {
    // A visitor's click chooses the language first, and showLanguage then
    // grabs the example of the tab shown in each group, this one included.
    if (!showingLanguage) {
        chooseTab(caller);
        return;
    }
    // An example already shown is shown again rather than grabbed again.
    var div = document.getElementById('grabbed-example');
    var file = name + '-example.html';
    if (div && div.getAttribute('data-example') === 'apis/' + project + '/' + file) {
        div.style.display = 'block';
        return;
    }
    grabSnippet(
        caller,
        project,
        file,
        'primary',
        'examplebtn',
        'grabbed-example');
}

function grabSnippet(caller, project, file, tag, btnClass, divId) {
    selectBtn(caller, caller.parentElement.children);
    let url = 'apis/' + project + '/' + file;
    // Load the example into the 'grabbed-example' div, then update the links.
    let element = document.getElementById(divId);
    element.style.display = 'block';
    // Only the answer to the latest request is shown, so a slow answer to an
    // earlier click can't replace the example chosen since. data-example
    // names the example only once it has loaded, so a failed one is tried
    // again on the next click.
    let request = (element.grabRequest || 0) + 1;
    element.grabRequest = request;
    element.removeAttribute('data-example');
    $('#' + divId).html('');
    $.get(url)
        .done(function(html) {
            if (element.grabRequest !== request) {
                return;
            }
            $('#' + divId).html($('<div>').append($.parseHTML(html)).find('#' + tag));
            updateLinks(project, divId);
            addLink(url, divId);
            element.setAttribute('data-example', url);
        })
        .fail(function() {
            if (element.grabRequest === request) {
                addLink(url, divId);
            }
        });
}

/**
 * Highlight the button chosen among the buttons supplied, as the buttons
 * that grab an example do.
 * @param caller the button chosen
 * @param btns the buttons to choose among
 */
function selectBtn(caller, btns) {
    for (var i = 0; i < btns.length; i++) {
        if (btns[i].classList.contains('b-btn--tab')) {
            btns[i].classList.toggle('b-btn--tab--is-active', btns[i] === caller);
        }
    }
}

/**
 * Choose the language of a snippet tab, for every group on this page and
 * for the rest of the visit.
 * @param caller the tab button
 * @param language the language e.g. 'php'
 */
function showSnippet(caller, language) {
    chooseTab(caller);
}
