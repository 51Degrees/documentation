@page Services_Cloud_HumanConfidence Deploy Human Confidence with the cloud

This guide puts a gate in front of the pages you choose. Before your server sends one of them, it gets Human Confidence for the visitor from the 51Degrees cloud and decides what to send. The worked example gates a retailer's product pages and price API, and the same gate suits a publisher's articles, a listing site's search results, a sign-up form, or any API that serves one person at a time.

You need a holding page, one server file in Node.js, PHP, or Python, and two keys. A @ref Services_Cloud_ResourceKeys "Resource Key" goes in the page, and the License Key from your plan stays on the server. There's no 51Degrees package to install on the server.

If you'd rather see how much of your traffic is people before you change what anyone gets, start with @ref HumanConfidence_Analytics.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

# How it works

1. The first request for a protected page gets a small holding page instead. It runs the 51Degrees script, posts what the script found to your server and reloads. A person sees it for a few seconds.
2. While the script runs, the browser also runs the 51Degrees browser tests. The cloud judges their answers and gives the page Human Confidence as a sealed result, and `HumanConfidenceSource` is Active. The browser can carry the sealed result, but it can't read or change it.
3. Your server sends the sealed result back to the cloud with its License Key, and the cloud answers with the value. This is called redeeming. A sealed result redeems once, within 10 seconds.
4. When the holding page posts no sealed result, for example because the tests couldn't run, the server treats the visit as Medium, as the cloud does for a sealed result that doesn't redeem.
5. The server caches the value in the session for 30 minutes. It serves the page for High. In the examples Medium goes to a challenge and Low to a page about licensing your data, which you change to suit your site.

The server never takes a value from the browser. A browser can send any value it likes, but it can't make a sealed result the cloud will redeem.

# Step 1. Create a Resource Key

[Create a Resource Key from this link](https://configure.51degrees.com/AQRVdgJ-fPDE5gU130g). It opens with the properties Human Confidence needs already ticked. Check that HumanConfidenceSource is ticked too, and tick it if it isn't. Add the License Key from your plan. A free License Key won't work, because Human Confidence starts at Pro.

Don't add other properties to this key. Some properties carry a script of their own that the holding page has to run, and each of those slows it down.

The key sits in the holding page where anyone can read it, so limit it to your own domains. The server redeems with the License Key alone, so the limit doesn't affect the server. To try the gate on your own computer, use a key with an empty domain list.

Only the Resource Key goes in the holding page. The License Key stays on your server, where it redeems the sealed results. Redeem with the License Key you added to the Resource Key. A License Key that belongs to another customer gets `unreadable`.

To check the key, open `https://cloud.51degrees.com/api/v4/YOUR_RESOURCE_KEY.json` in a browser. You should see High, Medium, or Low. The value comes from the request alone at this point, because no browser tests have run, so `humanconfidencesource` is Passive.

```json
"derived": {
  "humanconfidence": "High",
  "humanconfidencesource": "Passive"
}
```

# Step 2. Add the holding page

Save this as `holding.html` next to your server code. The server code in step 3 puts your Resource Key in place of `RESOURCE_KEY`.

```html
<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="robots" content="noindex">
  <title>One moment</title>
</head>
<body>
  <p>Checking your browser. This needs JavaScript and cookies.</p>
  <script>
    // Send what the 51Degrees script found to the server once. Then reload
    // to get the real page.
    var sent = false;
    function check(data) {
      if (sent || !navigator.cookieEnabled) return;
      sent = true;
      var values = new URLSearchParams();
      var derived = data && data.derived;
      if (derived && derived.humanconfidencesource === 'Active') {
        // A sealed result that only your server can redeem. Pass it on as
        // it is.
        values.append('sealedResult', derived.humanconfidence);
      }
      // Reload once the server has answered, or after five seconds if the
      // post fails or stalls.
      function reload() { location.reload(); }
      setTimeout(reload, 5000);
      fetch('/human-check', { method: 'POST', body: values })
        .then(reload, reload);
    }
    // Wait up to ten seconds for the script, then check without it.
    setTimeout(check, 10000);
  </script>
  <!-- Check once the 51Degrees script has finished. If the script cannot
       load, check anyway, and the server decides with what it has. -->
  <script src="https://cloud.51degrees.com/api/v4/RESOURCE_KEY.js"
          onload="fod.complete(check)" onerror="check()"></script>
</body>
</html>
```

- `fod.complete` calls `check` with the values once the script has finished, the browser tests included. The tests take a few seconds on a slow device, which is why the page waits up to ten seconds for them. After that the page checks without them, so the server's answer is Medium, and a sealed result that arrives later isn't used.
- The page posts the sealed result as soon as the script finishes, because a sealed result redeems only within 10 seconds.
- The page reloads once the server has answered the post, or after five more seconds if the post fails or stalls. A server that never got the post hasn't checked the session, so the reload gets the holding page again and the check runs again.
- The gate keeps its answer in a session cookie, so a browser with cookies turned off stays on the holding page, as do clients that don't run JavaScript, such as curl.
- If the page sets a Content Security Policy, the policy must allow the browser tests. See *What your page's Content Security Policy must allow* on @ref HumanConfidence_Overview.

# Step 3. Redeem on your server and decide

1. The server code sends the holding page to any session it has not checked, with `Cache-Control: no-store` so that no cache keeps the holding page.
2. When the holding page posts a sealed result to `/human-check`, the server redeems it. It posts `sealedResult`, the sealed result exactly as the page sent it, and `license`, the License Key, to `https://cloud.51degrees.com/api/v4/hc/redeem`.
3. When the holding page posts no sealed result, the server treats the visit as Medium. The server doesn't ask the cloud for a Passive value of its own, because a value for the server's own call says nothing about the visitor.
4. The server caches the value in the session, and every later request for a protected page or API uses the cached value.

The redeem call answers with `humanConfidence` and `status`. `status` says what happened to the sealed result, and `humanConfidence` is Medium for every `status` but `success`, because the value can't be worked out from a sealed result that didn't redeem.

| `status` | Meaning | `humanConfidence` |
| --- | --- | --- |
| `success` | The sealed result redeemed. | High, Medium, or Low, the value the cloud worked out. |
| `expired` | Genuine but older than 10 seconds. | Medium |
| `replayed` | Already redeemed. | Medium |
| `unreadable` | Not a sealed result this License Key can redeem, a missing or wrong transaction value, or a sealed result that was changed. The cloud doesn't say which. | Medium |
| `unconfirmed` | The cloud couldn't confirm that this is the first use. You can retry. | Medium |

Every answer about a sealed result is HTTP 200, except `unconfirmed`, which is HTTP 503. A `success` or `expired` answer also gives `verifiedAt` and `secondsSinceVerified`. A call the cloud refuses, for example one with a License Key it doesn't accept, gets an HTTP error status such as 401, and has no `humanConfidence`.

The examples read `status` and log it with the value. For `success`, `expired`, `replayed` and `unreadable` they use `humanConfidence` as the value, so every `status` but `success` gives Medium. They treat `unconfirmed` and a refused call as the cloud not answering, as the next paragraph describes, and log only the HTTP status, because the answer to a refused License Key repeats the key.

Things to check when you adapt the code:

- Redeem each sealed result once, and use the value for everything that visit needs, such as the gate and your analytics. A second redeem of the same sealed result answers `replayed`, and Medium.
- Keep the License Key on your server. The cloud refuses a License Key sent from a browser.
- A page can bind its sealed result to one transaction. Add a `transaction` parameter to the script's address, holding a single-use value your server issued for that page view. Your server then sends the same value to `hc/redeem` as `transaction`, and the sealed result doesn't redeem without it. The examples don't use one.
- A server that already calls the cloud for other properties can redeem in that call instead. It posts the sealed result as `humanconfidence` to `https://cloud.51degrees.com/api/v4/json`, with the License Key in the `X-51D-License-Key` header and `derived.humanconfidence` among the properties it names in `values`, and reads the value from `derived.humanconfidence`. The same rule applies, once and within 10 seconds.

If the cloud can't be reached, takes longer than 2 seconds to answer, answers `unconfirmed`, or refuses the call, the server lets the visitor through for that page and tries again on the next request, with a new sealed result. The example price API only answers sessions that are High, so it refuses calls until a check has worked.

@startsnippets
@showsnippet{node,Node.js}
@showsnippet{php,PHP}
@showsnippet{python,Python}
@defaultsnippet{Choose a language to see the server code.}
@startsnippet{node}
This uses Express and needs Node.js 18 or later. Save it as `server.mjs` next to `holding.html`, then run these two commands.

```bash
npm install express express-session
RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY SESSION_SECRET=any-long-random-text node server.mjs
```

```js
// A Human Confidence gate for Express.
import { readFileSync } from 'node:fs';
import express from 'express';
import session from 'express-session';

const CLOUD = 'https://cloud.51degrees.com/api/v4/';
const KEY = process.env.RESOURCE_KEY;
const LICENSE = process.env.LICENSE_KEY; // stays on the server, never in a page
const KEEP_MS = 30 * 60 * 1000; // ask the cloud again after 30 minutes
const TIMEOUT_MS = 2000; // 2 second limit, so a slow cloud cannot hang the website
const HOLDING_PAGE = readFileSync(new URL('holding.html', import.meta.url),
  'utf8').replace('RESOURCE_KEY', KEY);

// Redeems the sealed result the page posted. Returns High, Medium or Low,
// and Medium whenever status isn't success. Throws for unconfirmed (503)
// and for a refused call, which the caller treats as no answer.
async function redeem(sealedResult) {
  const response = await fetch(CLOUD + 'hc/redeem', {
    method: 'POST',
    body: new URLSearchParams({ sealedResult, license: LICENSE }),
    signal: AbortSignal.timeout(TIMEOUT_MS)
  });
  // Only the HTTP status, because a refused License Key is repeated in
  // the answer.
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const json = await response.json();
  console.log(`Human Confidence ${json.humanConfidence} (${json.status})`);
  return json.humanConfidence;
}

const app = express();
app.use(express.urlencoded({ extended: false }));
app.use(session({
  secret: process.env.SESSION_SECRET, resave: false, saveUninitialized: false
}));

// The holding page posts here. Redeem the sealed result, keep the answer.
app.post('/human-check', async (req, res) => {
  let answer = 'Medium'; // no sealed result, so the browser tests didn't run
  try {
    if (req.body?.sealedResult) {
      answer = await redeem(req.body.sealedResult);
    } else {
      console.log('Human Confidence Medium (no sealed result)');
    }
  } catch (error) {
    // The cloud could not answer. Let the visitor through once, and check
    // again on the next request.
    console.error('51Degrees:', error.message);
    req.session.human = { once: true };
    return res.sendStatus(204);
  }
  req.session.human = { answer, until: Date.now() + KEEP_MS };
  res.sendStatus(204);
});

// Pages for people. Unchecked sessions get the holding page.
function humansOnly(req, res, next) {
  const human = req.session.human;
  if (human?.once) {
    delete req.session.human; // checked again on the next request
    return next();
  }
  if (!human || human.until < Date.now()) {
    res.set('Cache-Control', 'no-store');
    return res.send(HOLDING_PAGE);
  }
  if (human.answer === 'High') return next();
  if (human.answer === 'Low') return res.redirect('/automated-access');
  res.redirect('/challenge'); // Medium or Unknown
}

// APIs answer only sessions the gate has let in.
function humansOnlyApi(req, res, next) {
  const human = req.session.human;
  if (human?.answer === 'High' && human.until > Date.now()) return next();
  res.sendStatus(403);
}

app.get('/products/:id', humansOnly,
  (req, res) => res.send('Product page with prices'));
app.get('/api/prices/:id', humansOnlyApi,
  (req, res) => res.json({ price: 19.99 }));
app.get('/challenge',
  (req, res) => res.send('Your CAPTCHA, sign-in, or notice goes here.'));
app.get('/automated-access', (req, res) => res.send('This page is for ' +
  'people. To use our prices in software, ask us about a data license.'));

app.listen(3000, () => console.log('Open http://localhost:3000/products/1'));
```
@endsnippet
@startsnippet{php}
This needs PHP 8 or later. Save it as `index.php` next to `holding.html`, then run this command to try it with the server built into PHP.

```bash
RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY php -S localhost:3000 index.php
```

```php
<?php
// A Human Confidence gate for PHP.
const CLOUD = 'https://cloud.51degrees.com/api/v4/';
const KEEP_SECONDS = 30 * 60; // ask the cloud again after 30 minutes
const TIMEOUT_SECONDS = 2; // 2 second limit, so a slow cloud cannot hang the website

session_start();

// Redeems the sealed result the page posted. Returns High, Medium or Low,
// and Medium whenever status isn't success. Returns null if the cloud could
// not answer in time, answered unconfirmed (503), or refused the call.
function redeem(string $sealedResult): ?string
{
    $body = @file_get_contents(CLOUD . 'hc/redeem', false,
        stream_context_create(['http' => [
            'method' => 'POST',
            'header' => 'Content-Type: application/x-www-form-urlencoded',
            'content' => http_build_query([
                'sealedResult' => $sealedResult,
                // The License Key stays on the server, never in a page.
                'license' => getenv('LICENSE_KEY'),
            ]),
            'timeout' => TIMEOUT_SECONDS,
        ]]));
    // An HTTP error status gives false.
    $json = $body === false ? null : json_decode($body, true);
    if (!isset($json['humanConfidence'])) {
        // Only the HTTP status, because a refused License Key is repeated in
        // the answer.
        error_log('51Degrees: ' . ($http_response_header[0] ?? 'no answer'));
        return null;
    }
    error_log("Human Confidence {$json['humanConfidence']} ({$json['status']})");
    return $json['humanConfidence'];
}

// The holding page posts here. Redeem the sealed result, keep the answer.
function human_check(): void
{
    http_response_code(204);
    $answer = 'Medium'; // no sealed result, so the browser tests didn't run
    if (!empty($_POST['sealedResult'])) {
        $answer = redeem($_POST['sealedResult']);
    } else {
        error_log('Human Confidence Medium (no sealed result)');
    }
    if ($answer === null) {
        // The cloud could not answer. Let the visitor through once, and check
        // again on the next request.
        $_SESSION['human'] = ['once' => true];
        return;
    }
    $_SESSION['human'] = ['answer' => $answer, 'until' => time() + KEEP_SECONDS];
}

// Pages for people. Unchecked sessions get the holding page.
function humans_only(): void
{
    $human = $_SESSION['human'] ?? null;
    if (!empty($human['once'])) {
        unset($_SESSION['human']); // checked again on the next request
        return;
    }
    if ($human === null || $human['until'] < time()) {
        header('Cache-Control: no-store');
        $page = file_get_contents(__DIR__ . '/holding.html');
        echo str_replace('RESOURCE_KEY', getenv('RESOURCE_KEY'), $page);
        exit;
    }
    if ($human['answer'] === 'Low') {
        header('Location: /automated-access');
        exit;
    }
    if ($human['answer'] !== 'High') {
        header('Location: /challenge'); // Medium or Unknown
        exit;
    }
}

// APIs answer only sessions the gate has let in.
function humans_only_api(): void
{
    $human = $_SESSION['human'] ?? null;
    if (($human['answer'] ?? null) !== 'High' || $human['until'] < time()) {
        http_response_code(403);
        exit;
    }
}

$path = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
if ($path === '/human-check' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    human_check();
} elseif (str_starts_with($path, '/products/')) {
    humans_only();
    echo 'Product page with prices';
} elseif (str_starts_with($path, '/api/prices/')) {
    humans_only_api();
    header('Content-Type: application/json');
    echo json_encode(['price' => 19.99]);
} elseif ($path === '/challenge') {
    echo 'Your CAPTCHA, sign-in, or notice goes here.';
} elseif ($path === '/automated-access') {
    echo 'This page is for people. To use our prices in software, '
        . 'ask us about a data license.';
} else {
    http_response_code(404);
}
```
@endsnippet
@startsnippet{python}
This uses Flask and needs Python 3.9 or later. Save it as `app.py` next to `holding.html`, then run these two commands.

```bash
pip install flask
RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY SECRET_KEY=any-long-random-text python app.py
```

```python
# A Human Confidence gate for Flask.
import functools
import json
import os
import pathlib
import time
import urllib.parse
import urllib.request

from flask import Flask, abort, redirect, request, session

CLOUD = 'https://cloud.51degrees.com/api/v4/'
KEY = os.environ['RESOURCE_KEY']
LICENSE = os.environ['LICENSE_KEY']  # stays on the server, never in a page
KEEP_SECONDS = 30 * 60  # ask the cloud again after 30 minutes
TIMEOUT_SECONDS = 2  # 2 second limit, so a slow cloud cannot hang the website
HOLDING_PAGE = (pathlib.Path(__file__).with_name('holding.html')
                .read_text().replace('RESOURCE_KEY', KEY))

app = Flask(__name__)
app.secret_key = os.environ['SECRET_KEY']


def redeem(sealed_result):
    """Redeems the sealed result the page posted. Returns High, Medium or
    Low, and Medium whenever status isn't success. Raises an error for
    unconfirmed (503) and for a refused call, which the caller treats as no
    answer. The error names only the HTTP status, never the License Key."""
    body = urllib.parse.urlencode({'sealedResult': sealed_result,
                                   'license': LICENSE}).encode()
    with urllib.request.urlopen(CLOUD + 'hc/redeem', body,
                                timeout=TIMEOUT_SECONDS) as response:
        answer = json.load(response)
    app.logger.warning('Human Confidence %s (%s)',
                       answer['humanConfidence'], answer['status'])
    return answer['humanConfidence']


@app.post('/human-check')
def human_check():
    """The holding page posts here. Redeem the sealed result, keep the
    answer."""
    answer = 'Medium'  # no sealed result, so the browser tests didn't run
    sealed_result = request.form.get('sealedResult')
    try:
        if sealed_result:
            answer = redeem(sealed_result)
        else:
            app.logger.warning('Human Confidence Medium (no sealed result)')
    except (OSError, ValueError, KeyError) as error:
        # The cloud could not answer. Let the visitor through once, and check
        # again on the next request.
        app.logger.error('51Degrees: %s', error)
        session['human'] = {'once': True}
        return '', 204
    session['human'] = {'answer': answer, 'until': time.time() + KEEP_SECONDS}
    return '', 204


def humans_only(view):
    """Pages for people. Unchecked sessions get the holding page."""
    @functools.wraps(view)
    def gated(*args, **kwargs):
        human = session.get('human')
        if human and human.get('once'):
            session.pop('human')  # checked again on the next request
            return view(*args, **kwargs)
        if not human or human['until'] < time.time():
            return HOLDING_PAGE, {'Cache-Control': 'no-store'}
        if human['answer'] == 'High':
            return view(*args, **kwargs)
        if human['answer'] == 'Low':
            return redirect('/automated-access')
        return redirect('/challenge')  # Medium or Unknown
    return gated


def humans_only_api(view):
    """APIs answer only sessions the gate has let in."""
    @functools.wraps(view)
    def gated(*args, **kwargs):
        human = session.get('human')
        if (human and human.get('answer') == 'High'
                and human['until'] > time.time()):
            return view(*args, **kwargs)
        abort(403)
    return gated


@app.get('/products/<id>')
@humans_only
def product(id):
    return 'Product page with prices'


@app.get('/api/prices/<id>')
@humans_only_api
def price(id):
    return {'price': 19.99}


@app.get('/challenge')
def challenge():
    return 'Your CAPTCHA, sign-in, or notice goes here.'


@app.get('/automated-access')
def automated_access():
    return ('This page is for people. To use our prices in software, '
            'ask us about a data license.')


if __name__ == '__main__':
    app.run(port=3000)
```
@endsnippet

# Step 4. Decide what each value gets

| Value | What it means | Pages | APIs |
| ------ | ------------- | ----- | ---- |
| High | High confidence that a person is reading the page. | Show the page. | Answer the call. |
| Medium | It could be a person or a script. | Challenge with a CAPTCHA, a sign-in, or a notice, [like ours](https://51degrees.com/suspicious). | Refuse with `403` until the visitor passes the challenge. |
| Low | Almost certainly no person is reading it. | Send the visitor to a page that says how to license your content or data, [like ours](https://51degrees.com/ai-notice), and log the visit. | Refuse with `403` and log the call. |
| Unknown | There is insufficient evidence to give a rating. | Treat it as Medium. | Refuse with `403`. |

A Low visit is almost always software, so you can serve it something made for software rather than a page made for people. The examples refuse it, and these are the other treatments websites use, alone or together:

- **The page without what you sell.** A retailer serves the product page without prices and stock, a listing site answers a search with no contact details, and a publisher serves the first paragraph of the article.
- **Content for machines.** Serve the same content as Markdown or plain text instead of HTML, with no navigation, scripts, or ads, so software gets what it came for cheaply and your page for people stays as it is.
- **Your license terms.** Serve the terms the software has to accept to use your content, with a way to get a license. Ours is [the AI notice](https://51degrees.com/ai-notice). The Movement for an Open Web's [Search Only Contract](https://m4ow.uk/socw/3.txt) is a published set of terms any website can adopt, and the [robots.txt generator](https://51degrees.com/robots-txt) writes a robots.txt that cites it.
- **No ads.** Leave the ad slots empty, so nobody pays to show an ad to a script.
- **A block.** Refuse with `403`, as the example API does, and log the visit.

Whatever Low gets, send Medium somewhere a person can prove themselves, and let the search engines you want through by name.

The examples send Medium and Unknown to `/challenge` and Low to `/automated-access`, and the example price API refuses every session that is not High. Replace those two pages with your own. When a visitor passes your challenge, record that in the session apart from the Human Confidence value, and let a session that has passed through to your pages and APIs. Passing your challenge never changes the value, so your analytics keep the value the cloud gave.

Search engine crawlers get the holding page too, like any session the gate has not checked. If your product pages must appear in search results, let genuine search engine crawlers skip the gate. [Google](https://developers.google.com/crawling/docs/crawlers-fetchers/verify-google-requests) and [Bing](https://www.bing.com/webmasters/help/how-to-verify-bingbot-3905dc26) explain how to check that a crawler really is theirs.

# Test it

Start one of the servers with your keys and try the following. The addresses are the same whichever server you run.

1. Run `curl -i http://localhost:3000/products/1`. You get the holding page. curl runs no JavaScript, so it never gets further.
2. Run `curl -i http://localhost:3000/api/prices/1`. The response is `403 Forbidden`. Nothing has checked the session yet.
3. Open http://localhost:3000/products/1 in your browser. After a few seconds the browser shows the product page for High, the challenge page for Medium, or the page at `/automated-access` for Low. The server logs a line such as `Human Confidence High (success)`, meaning the server redeemed the sealed result. `Human Confidence Medium (no sealed result)` means the browser tests didn't run, or didn't finish within ten seconds.
4. If your browser got the product page, open http://localhost:3000/api/prices/1 in the same browser. The price API answers, because the session is High.

# Find out more

- [Bots and humans](https://51degrees.com/bots-and-humans)
- [How likely is your traffic to be from real humans?](https://51degrees.com/blog/how-to-detect-bot-traffic-and-charge-ai), our post on what each answer means
- [Robots.txt generator](https://51degrees.com/robots-txt)
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Derived%7CHuman%20Detection)
- @ref Services_Cloud_ResourceKeys
- @ref HumanConfidence_Analytics

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
