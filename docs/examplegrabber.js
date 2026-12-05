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

/**
 * Get the language a snippet tab shows, from its data-lang attribute, or
 * from the showSnippet call in its onclick on a page built before that
 * attribute was added.
 * @param btn the tab button
 * @return the language e.g. 'php', or null if the button is not a snippet tab
 */
function getTabLanguage(btn) {
    var language = btn.getAttribute('data-lang');
    if (language) {
        return language;
    }
    var match = /showSnippet\(\s*this\s*,\s*'([^']+)'/.exec(btn.getAttribute('onclick') || '');
    return match ? match[1] : null;
}

/**
 * Show one language in every snippet group on the page. A group without
 * that language shows its first tab. The tab highlighted is always the one
 * whose text is shown, and the "Select a language" text is never shown.
 * @param language the language to show, or null for the first tab of each
 */
function showLanguage(language) {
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
        var shown = tabs[0];
        for (var j = 0; j < tabs.length; j++) {
            if (getTabLanguage(tabs[j]) === language) {
                shown = tabs[j];
                break;
            }
        }
        var shownLanguage = getTabLanguage(shown);
        for (var j = 0; j < tabs.length; j++) {
            tabs[j].classList.toggle('b-btn--tab--is-active', tabs[j] === shown);
        }
        for (var j = 0; j < texts.length; j++) {
            texts[j].style.display =
                texts[j].getAttribute('data-lang') === shownLanguage ? 'block' : 'none';
        }
    }
}

$(document).ready(function() { showLanguage(readSnippetLanguage()); });

/**
 * Grab the example from the target language project, parse, and place in
 * the 'grabbed-example' div.
 * @param caller the button which called the function.
 * @param project the repository name to get the example from
 * e.g. 'device-detection-cxx'.
 * @param name the name of the example to get e.g. '_hash_2_getting_started_8cpp'.
 */
function grabExample(caller, project, name) {
    grabSnippet(
        caller,
        project,
        name + '-example.html',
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

    $('#' + divId)
        .html('')
        .load(url + ' #' + tag, function(response, status) {
            if (status === 'error' && getVersion() === '4.5') {
                url = 'apis/' + project + '/' + file;
                $('#' + divId)
                    .html('')
                    .load(url + ' #' + tag, function() {
                        updateLinks(project, divId);
                        addLink(url, divId);
                    });
            } else {
                updateLinks(project, divId);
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
    writeSnippetLanguage(language);
    showLanguage(language);
}
