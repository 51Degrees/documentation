@page Services_Cloud_HumanConfidence Deploy Human Confidence with the cloud

This guide puts a gate in front of the pages you choose. Before your server sends one of them, it gets Human Confidence for the visitor from the 51Degrees cloud and decides what to send. The worked example gates a retailer's product pages and price API, and the same gate suits a publisher's articles, a listing site's search results, a sign-up form, or any API that serves one person at a time.

You need a holding page, one server file in Node.js, PHP, or Python, a @ref Services_Cloud_ResourceKeys "Resource Key", and a License Key with Human Confidence. The server uses the 51Degrees package for its language, whose Cloud Request Engine redeems the sealed result for you. The same classes are in the .NET, Java, and Rust packages, as @ref HumanConfidence_Cloud_Classes "the classes in each language" lists.

If you'd rather see how much of your traffic is people before you change what anyone gets, start with @ref HumanConfidence_Analytics.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

# How it works

1. The first request for a protected page gets a small holding page instead. Your server asks its Cloud Request Engine for a new Human Confidence page, which gives a page id and the address of the 51Degrees script. The engine keeps a transaction for that page on your server, and the script's address carries the transaction to the cloud.
2. The holding page runs the 51Degrees script, and the browser runs the browser tests. When the script completes, the page posts `humanconfidence`, which is a sealed result, and the page id to your server, then reloads. A person sees it for a few seconds.
3. Your server adds the two values to a Flow Data as evidence and processes it. The Cloud Request Engine redeems the sealed result in its normal call to the cloud, and your code reads `HumanConfidence` and `HumanConfidenceSource`. The server keeps the value in the session for 30 minutes.
4. The server serves the page for High. In the examples Medium goes to a challenge and Low to a page about licensing your data, which you change to suit your site. The check is done on the server because anything a browser sends can be forged.

# Step 1. Create a Resource Key

[Create a Resource Key from this link](https://configure.51degrees.com/AQRVdgJ-fPDE5gU130g). It opens with the properties Human Confidence needs already ticked. Check that HumanConfidenceSource is ticked too, and tick it if it isn't. Add the License Key from your plan. A free License Key won't work, because Human Confidence starts at Pro.

Don't add other properties to this key. Some properties carry a script of their own that the holding page has to run, and each of those slows it down.

Leave the domain list empty. The server's Cloud Request Engine calls the cloud with the same key, and a server request has no `Origin` header, so a key limited to domains fails with `401` and `This resource key is not authorised for the domain ''`. If you want the limit anyway, give the Cloud Request Engine one of your domains as its request origin, for example `cloudRequestOrigin` in Node.js.

The Resource Key goes in the holding page. The License Key stays on your server, in the Cloud Request Engine's settings, and never goes in a page or a log.

# Step 2. Add the holding page

Save this as `holding.html` next to your server code. The server code in step 3 puts the page id in place of `__PAGE__` and the script's address in place of `__SCRIPT__`, new for every holding page it sends.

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
    var PAGE = "__PAGE__";
    var sent = false;
    // Send the sealed result and the page id to the server once, whatever
    // HumanConfidenceSource says. Then reload to get the real page.
    function check(data) {
      if (sent || !navigator.cookieEnabled) return;
      sent = true;
      var derived = (data && data.derived) || {};
      var form = new URLSearchParams();
      form.set('humanconfidence', derived.humanconfidence || '');
      form.set('humanconfidencepage', PAGE);
      fetch('/human-check', { method: 'POST', body: form })
        .then(function () { location.reload(); });
    }
    // Never hold a visitor for more than ten seconds.
    setTimeout(check, 10000);
  </script>
  <!-- Check once the 51Degrees script has finished. If the script cannot
       load, check anyway, and the server decides with what it has. -->
  <script src="__SCRIPT__" onload="fod.complete(check)" onerror="check()"></script>
</body>
</html>
```

- The page always sends `humanconfidence`, Passive or Active. It never reads `HumanConfidenceSource` to decide, because only your server can redeem the sealed result.
- Clients that don't run JavaScript, such as curl, stay on the holding page.
- @ref HumanConfidence_Overview says what the page's Content Security Policy must allow for the browser tests to run.

# Step 3. Redeem on your server and decide

1. The server code sends the holding page to any session it has not checked, with `Cache-Control: no-store`, because every copy carries its own page id and transaction.
2. When the holding page posts to `/human-check`, the server adds `humanconfidence` and `humanconfidencepage` to a Flow Data as the evidence `query.humanconfidence` and `query.humanconfidencepage`, and processes it. It reads `HumanConfidence` from the `derived` element data and keeps it in the session.
3. Every later request for a protected page or API uses the value in the session.

Things to check when you adapt the code:

- The Cloud Request Engine keeps each transaction on the server that sent the holding page, so the post from that page has to reach the same server. Behind a load balancer, send a visitor's requests to one server. PHP keeps them in files, so servers that share the folder can share them, as the comment in the PHP code says.
- When the sealed result doesn't redeem, `HumanConfidence` is Medium and `HumanConfidenceSource` has no value. The message on `HumanConfidenceSource` says what happened and what to do, and each example logs it.
- When the holding page posts no sealed result, for example because the script couldn't load, the server doesn't call the cloud and treats the visit as it treats Medium.

If the cloud can't be reached, or takes longer than 2 seconds to answer, the sealed result isn't redeemed, so the visitor gets Medium and your challenge (step 4). The example price API only answers sessions that are High, so it refuses calls until a check has worked.

@startsnippets
@showsnippet{node,Node.js}
@showsnippet{php,PHP}
@showsnippet{python,Python}
@defaultsnippet{Choose a language to see the server code.}
@startsnippet{node}
This uses Express and needs Node.js 18 or later. Save it as `server.js` next to `holding.html`, then run these two commands.

```bash
npm install express express-session fiftyone.pipeline.core fiftyone.pipeline.cloudrequestengine
RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY SESSION_SECRET=any-long-random-text node server.js
```

```js
// A Human Confidence gate for Express.
const { readFileSync } = require('node:fs');
const { join } = require('node:path');
const express = require('express');
const session = require('express-session');
const { PipelineBuilder } = require('fiftyone.pipeline.core');
const { CloudRequestEngine, DerivedCloudEngine } =
  require('fiftyone.pipeline.cloudrequestengine');

const KEEP_MS = 30 * 60 * 1000; // check again after 30 minutes
const TIMEOUT_SECONDS = 2; // so a slow cloud cannot hang the website
const HOLDING_PAGE = readFileSync(join(__dirname, 'holding.html'), 'utf8');

// The License Key stays here. The engine redeems sealed results with it,
// and keeps each page's transaction in this process.
const engine = new CloudRequestEngine({
  resourceKey: process.env.RESOURCE_KEY,
  licenseKey: process.env.LICENSE_KEY,
  timeoutSeconds: TIMEOUT_SECONDS
});
const pipeline = new PipelineBuilder({
  addJavaScriptBuilder: false,
  suppressProcessExceptions: true
})
  .add(engine)
  .add(new DerivedCloudEngine())
  .build();

const app = express();
// Behind a load balancer or CDN, uncomment this so req.ip is the visitor.
// app.set('trust proxy', 1);
app.use(express.urlencoded({ extended: false }));
app.use(session({
  secret: process.env.SESSION_SECRET, resave: false, saveUninitialized: false
}));

// The holding page posts the sealed result and its page id here.
app.post('/human-check', async (req, res) => {
  let answer = null;
  const sealed = String(req.body.humanconfidence ?? '');
  if (sealed.trim() !== '') {
    const flowData = pipeline.createFlowData();
    flowData.evidence.add('query.humanconfidence', sealed);
    flowData.evidence.add('query.humanconfidencepage',
      String(req.body.humanconfidencepage ?? ''));
    await flowData.process();
    const { humanconfidence, humanconfidencesource } = flowData.derived;
    if (humanconfidence.hasValue) answer = humanconfidence.value;
    if (!humanconfidencesource.hasValue) {
      // Medium, because the sealed result didn't redeem. This says why.
      console.log('51Degrees:', humanconfidencesource.noValueMessage);
    }
  }
  if (answer === 'Low') console.log('Low:', req.ip, req.get('user-agent'));
  req.session.human = { answer, until: Date.now() + KEEP_MS };
  res.sendStatus(204);
});

// Pages for people. Unchecked sessions get the holding page.
function humansOnly(req, res, next) {
  const human = req.session.human;
  if (!human || human.until < Date.now()) {
    // A new page id and transaction for every holding page.
    const { page, script } = engine.newHumanConfidencePage();
    res.set('Cache-Control', 'no-store');
    return res.send(HOLDING_PAGE
      .replace('__PAGE__', page)
      .replace('__SCRIPT__', script));
  }
  if (human.answer === 'High') return next();
  if (human.answer === 'Low') return res.redirect('/automated-access');
  res.redirect('/challenge'); // Medium, or no value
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
This needs PHP 8 or later and Composer. Save it as `index.php` next to `holding.html`, then run these two commands to try it with the server built into PHP.

```bash
composer require 51degrees/fiftyone.pipeline.cloudrequestengine
RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY php -S localhost:3000 index.php
```

```php
<?php
// A Human Confidence gate for PHP.
require __DIR__ . '/vendor/autoload.php';

use fiftyone\pipeline\cloudrequestengine\CloudRequestEngine;
use fiftyone\pipeline\cloudrequestengine\DerivedCloudEngine;
use fiftyone\pipeline\cloudrequestengine\HumanConfidenceTransactions;
use fiftyone\pipeline\core\PipelineBuilder;

const KEEP_SECONDS = 30 * 60; // check again after 30 minutes
const TIMEOUT_SECONDS = 2; // so a slow cloud cannot hang the website

session_start();

// PHP keeps nothing between requests, so each page's transaction is kept
// in a file, in a folder in the system's temporary folder. Servers behind
// one load balancer can give the constructor a folder they share.
$transactions = new HumanConfidenceTransactions();

// The holding page posts the sealed result and its page id here.
function human_check(HumanConfidenceTransactions $transactions): void
{
    $answer = null;
    $sealed = (string) ($_POST['humanconfidence'] ?? '');
    if (trim($sealed) !== '') {
        try {
            // The License Key stays here. The engine redeems with it.
            $pipeline = (new PipelineBuilder([
                'addJavaScriptBuilder' => false,
                'suppressProcessExceptions' => true,
            ]))
                ->add(new CloudRequestEngine([
                    'resourceKey' => getenv('RESOURCE_KEY'),
                    'licenseKey' => getenv('LICENSE_KEY'),
                    'timeoutSeconds' => TIMEOUT_SECONDS,
                    'humanConfidenceTransactions' => $transactions,
                ]))
                ->add(new DerivedCloudEngine())
                ->build();
            $flowData = $pipeline->createFlowData();
            $flowData->evidence->set('query.humanconfidence', $sealed);
            $flowData->evidence->set('query.humanconfidencepage',
                (string) ($_POST['humanconfidencepage'] ?? ''));
            $flowData->process();
            $value = $flowData->derived->humanconfidence;
            $source = $flowData->derived->humanconfidencesource;
            if ($value->hasValue) {
                $answer = $value->value;
            }
            if (!$source->hasValue) {
                // Medium, because the sealed result didn't redeem. This
                // says why.
                error_log('51Degrees: ' . $source->noValueMessage);
            }
        } catch (\Exception $e) {
            // The pipeline could not be built, for example because the
            // cloud could not be reached.
            error_log('51Degrees: the check did not complete.');
        }
    }
    if ($answer === 'Low') {
        error_log('Low: ' . $_SERVER['REMOTE_ADDR'] . ' '
            . ($_SERVER['HTTP_USER_AGENT'] ?? ''));
    }
    $_SESSION['human'] = ['answer' => $answer, 'until' => time() + KEEP_SECONDS];
    http_response_code(204);
}

// Pages for people. Unchecked sessions get the holding page.
function humans_only(HumanConfidenceTransactions $transactions): void
{
    $human = $_SESSION['human'] ?? null;
    if ($human === null || $human['until'] < time()) {
        // A new page id and transaction for every holding page.
        $page = $transactions->newPage();
        header('Cache-Control: no-store');
        echo strtr(file_get_contents(__DIR__ . '/holding.html'), [
            '__PAGE__' => $page->pageId(),
            '__SCRIPT__' => htmlspecialchars($page->scriptUrl(
                'https://cloud.51degrees.com/api/v4/', getenv('RESOURCE_KEY'))),
        ]);
        exit;
    }
    if ($human['answer'] === 'Low') {
        header('Location: /automated-access');
        exit;
    }
    if ($human['answer'] !== 'High') {
        header('Location: /challenge'); // Medium, or no value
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
    human_check($transactions);
} elseif (str_starts_with($path, '/products/')) {
    humans_only($transactions);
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
This uses Flask and needs Python 3.10 or later. Save it as `app.py` next to `holding.html`, then run these two commands.

```bash
pip install flask fiftyone-pipeline-cloudrequestengine
RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY SECRET_KEY=any-long-random-text python app.py
```

```python
# A Human Confidence gate for Flask.
import functools
import os
import pathlib
import time

from flask import Flask, abort, redirect, request, session

from fiftyone_pipeline_cloudrequestengine.cloudrequestengine import \
    CloudRequestEngine
from fiftyone_pipeline_cloudrequestengine.humanconfidence import \
    DerivedCloud, HumanConfidenceTransactions
from fiftyone_pipeline_core.pipelinebuilder import PipelineBuilder

CLOUD = 'https://cloud.51degrees.com/api/v4/'
KEY = os.environ['RESOURCE_KEY']
KEEP_SECONDS = 30 * 60  # check again after 30 minutes
TIMEOUT_SECONDS = 2  # so a slow cloud cannot hang the website
HOLDING_PAGE = pathlib.Path(__file__).with_name('holding.html').read_text()

# Each page's transaction is kept in this process.
TRANSACTIONS = HumanConfidenceTransactions()

app = Flask(__name__)
app.secret_key = os.environ['SECRET_KEY']
# Behind a load balancer or CDN, uncomment these so remote_addr is the visitor.
# from werkzeug.middleware.proxy_fix import ProxyFix
# app.wsgi_app = ProxyFix(app.wsgi_app, x_for=1)


@functools.cache
def pipeline():
    """Built on first use. The License Key stays here, and the engine
    redeems with it."""
    return (PipelineBuilder({'add_javascript_builder': False,
                             'suppress_process_exceptions': True})
            .add(CloudRequestEngine({
                'resource_key': KEY,
                'license_key': os.environ['LICENSE_KEY'],
                'timeout_seconds': TIMEOUT_SECONDS,
                'human_confidence_transactions': TRANSACTIONS}))
            .add(DerivedCloud())
            .build())


@app.post('/human-check')
def human_check():
    """The holding page posts the sealed result and its page id here."""
    answer = None
    sealed = request.form.get('humanconfidence', '')
    if sealed.strip():
        try:
            flowdata = pipeline().create_flowdata()
            flowdata.evidence.add('query.humanconfidence', sealed)
            flowdata.evidence.add('query.humanconfidencepage',
                                  request.form.get('humanconfidencepage', ''))
            flowdata.process()
            value = flowdata.derived.get('humanconfidence')
            source = flowdata.derived.get('humanconfidencesource')
            if value.has_value():
                answer = value.value()
            if not source.has_value():
                # Medium, because the sealed result didn't redeem. This
                # says why.
                app.logger.warning('51Degrees: %s', source.no_value_message())
        except Exception:
            # The pipeline could not be built, for example because the
            # cloud could not be reached.
            app.logger.error('51Degrees: the check did not complete.')
    if answer == 'Low':
        app.logger.warning('Low: %s %s', request.remote_addr,
                           request.user_agent)
    session['human'] = {'answer': answer, 'until': time.time() + KEEP_SECONDS}
    return '', 204


def humans_only(view):
    """Pages for people. Unchecked sessions get the holding page."""
    @functools.wraps(view)
    def gated(*args, **kwargs):
        human = session.get('human')
        if not human or human['until'] < time.time():
            # A new page id and transaction for every holding page.
            page = TRANSACTIONS.issue()
            html = (HOLDING_PAGE.replace('__PAGE__', page.id)
                    .replace('__SCRIPT__', page.script_url(CLOUD, KEY)))
            return html, {'Cache-Control': 'no-store'}
        if human['answer'] == 'High':
            return view(*args, **kwargs)
        if human['answer'] == 'Low':
            return redirect('/automated-access')
        return redirect('/challenge')  # Medium, or no value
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
@endsnippets

# What the package does for you

The Cloud Request Engine handles the parts that are easy to get wrong.

- It makes a new transaction for every page, keeps it on the server, and uses it once, so a sealed result redeems only for the page it was made for. Your code carries the page id and the script's address into the page, and never makes or reads a transaction.
- It never sends the page id, `humanconfidencepage`, to the cloud.
- It never caches a request that carries a sealed result, or a response that carries one. It also never caches a request whose evidence holds `session-id`, `sequence`, `ja4`, or `h2`, because the answer to such a request is made for that request alone.
- It never writes the sealed result, the License Key, or the transaction to a log or an error message, and never puts the License Key in anything a page receives.
- It redeems a sealed result once for each request, however many times your code reads the two properties.

Keeping the value your server got in the session, as the examples do, is fine. Each sealed result redeems once, so reuse the value rather than sending the same sealed result again.

# Step 4. Decide what each value gets

| Value | What it means | Pages | APIs |
| ------ | ------------- | ----- | ---- |
| High | High confidence that a person is reading the page. | Show the page. | Answer the call. |
| Medium | It could be a person or a script. | Challenge with a CAPTCHA, a sign-in, or a notice, [like ours](https://51degrees.com/suspicious). | Refuse with `403` until the visitor passes the challenge. |
| Low | Almost certainly no person is reading it. | Send the visitor to a page that says how to license your content or data, [like ours](https://51degrees.com/ai-notice), and log the visit. | Refuse with `403` and log the call. |

A Medium that comes with no `HumanConfidenceSource` means the sealed result didn't redeem, and the message the example logs says why. Treat it as any other Medium.

A Low visit is almost always software, so you can serve it something made for software rather than a page made for people. The examples refuse it, and these are the other treatments websites use, alone or together:

- **The page without what you sell.** A retailer serves the product page without prices and stock, a listing site answers a search with no contact details, and a publisher serves the first paragraph of the article.
- **Content for machines.** Serve the same content as Markdown or plain text instead of HTML, with no navigation, scripts, or ads, so software gets what it came for cheaply and your page for people stays as it is.
- **Your license terms.** Serve the terms the software has to accept to use your content, with a way to get a license. Ours is [the AI notice](https://51degrees.com/ai-notice). The Movement for an Open Web's [Search Only Contract](https://m4ow.uk/socw/3.txt) is a published set of terms any website can adopt, and the [robots.txt generator](https://51degrees.com/robots-txt) writes a robots.txt that cites it.
- **No ads.** Leave the ad slots empty, so nobody pays to show an ad to a script.
- **A block.** Refuse with `403`, as the example API does, and log the visit.

Whatever Low gets, send Medium somewhere a person can prove themselves, and let the search engines you want through by name.

The examples send Medium, and a visit with no value, to `/challenge` and Low to `/automated-access`, and the example price API refuses every session that is not High. Replace those two pages with your own. When a visitor passes your challenge, set the value in the session to High so they can carry on.

Search engine crawlers get the holding page too, like any session the gate has not checked. If your product pages must appear in search results, let genuine search engine crawlers skip the gate. [Google](https://developers.google.com/crawling/docs/crawlers-fetchers/verify-google-requests) and [Bing](https://www.bing.com/webmasters/help/how-to-verify-bingbot-3905dc26) explain how to check that a crawler really is theirs.

# The classes in each language {#HumanConfidence_Cloud_Classes}

Every 51Degrees package gives the same three parts. The examples linked below run them end to end.

| Language | New page, with its page id and script address | Reading the two properties after the Cloud Request Engine redeems | Example |
| --- | --- | --- | --- |
| .NET | `CloudRequestEngine.IssueHumanConfidencePage()`, giving `HumanConfidencePage.Id` and `ScriptUrl(cloudEndpoint, resourceKey)` | `IDerivedCloudData.HumanConfidence` and `HumanConfidenceSource`, from a `DerivedCloudEngine` | [HumanConfidence](https://github.com/51Degrees/51degrees-dotnet/tree/main/pipeline/Examples/HumanConfidence) |
| Java | `CloudRequestEngineDefault.newHumanConfidencePage()`, giving `getId()` and `scriptAddress(address)` | `HumanConfidenceElement.HUMAN_CONFIDENCE` and `HUMAN_CONFIDENCE_SOURCE`, under `HumanConfidenceElement.ELEMENT_DATA_KEY` | [human-confidence](https://github.com/51Degrees/51degrees-java/tree/main/examples/device-detection/web/human-confidence) |
| Node.js | `CloudRequestEngine.newHumanConfidencePage()`, giving `page` and `script` | `flowData.derived.humanconfidence` and `humanconfidencesource`, from a `DerivedCloudEngine` | [human-confidence-web](https://github.com/51Degrees/51degrees-node/tree/main/pipeline/fiftyone.pipeline.cloudrequestengine/examples/human-confidence-web) |
| PHP | `HumanConfidenceTransactions::newPage()`, giving `pageId()` and `scriptUrl($endpoint, $resourceKey)` | `$flowData->derived->humanconfidence` and `humanconfidencesource`, from a `DerivedCloudEngine` | [HumanConfidenceWeb.php](https://github.com/51Degrees/51degrees-php/blob/main/device-detection/cloud/examples/cloud/classes/HumanConfidenceWeb.php) |
| Python | `HumanConfidenceTransactions.issue()`, giving `id` and `script_url(cloud_endpoint, resource_key)` | `flowdata.derived.get('humanconfidence')` and `'humanconfidencesource'`, from a `DerivedCloud` | [humanconfidence_web](https://github.com/51Degrees/51degrees-python/tree/main/pipeline/fiftyone_pipeline_cloudrequestengine/examples/src/fiftyone_pipeline_examples/cloud/humanconfidence_web) |
| Rust | `CloudRequestEngine::human_confidence_page()`, or `HumanConfidenceTransactions::issue()`, giving `id()` and `script_url(endpoint, resource_key)` | `human_confidence(&data)`, giving `human_confidence()` and `human_confidence_source()` | [human-confidence-examples](https://github.com/51Degrees/51degrees-rust/tree/main/examples/human-confidence-examples) |

The Cloud Request Engine redeems only when it has a License Key, set with `SetLicenseKey` in .NET, `setLicenseKey` in Java, `licenseKey` in Node.js and PHP, `license_key` in Python, and `license_key` on the builder in Rust.

# Other ways to redeem

The Pipeline is the normal route. Two others suit a server that doesn't run a Pipeline. With either of them your server makes the transaction itself, a new random value for each page, adds it to the script's address as `transaction`, keeps it on the server, and sends it with the sealed result. It also gets a status as well as the value.

**The Human Confidence class library.** Each language's 51Did package carries it, beside the 51Did client.

| Language | Package | Class and method | Status |
| --- | --- | --- | --- |
| .NET | `FiftyOne.Did` | `new HumanConfidenceClient(licenseKey)`, then `RedeemSealedResultAsync(sealedResult, transaction)` | `HumanConfidenceRedeemResult.Redemption` |
| Java | `com.51degrees:pipeline.did` | `new HumanConfidenceClient(licenseKey)`, then `redeem(sealedResult, transaction)` | `HumanConfidenceRedeemResult.getOutcome()` |
| Node.js | `fiftyone.pipeline.did` | `new HumanConfidenceClient({ licenseKey })`, then `redeem(sealedResult, transaction)` | `status` |
| PHP | `51degrees/fiftyone.pipeline.did` | `new HumanConfidenceClient($licenseKey)`, then `redeem($sealedResult, $transaction)` | `status` |
| Python | `fiftyone-pipeline-did` | `HumanConfidenceClient(license_key)`, then `await redeem(sealed_result, transaction)` | `status` |
| Rust | `fodid-client` | `HumanConfidenceClient::builder(license_key).build()`, then `redeem(sealed_result, Some(transaction)).await` | `outcome()` |

Each result also gives the value and the source, for example `humanConfidence` and `humanConfidenceSource` in Node.js.

**Your own request.** Post a form to `%https://cloud.51degrees.com/api/v4/hc/redeem` with `sealedResult`, `transaction`, and `license`, the License Key. The answer is a JSON object with `humanConfidence`, `status`, and, where `status` is `success`, `humanConfidenceSource`. Where `status` is `success` or `expired`, it also has `verifiedAt`, when the cloud checked the sealed result, and `secondsSinceVerified`.

Both routes give one of these statuses.

| Status | What it means | What to do |
| ------ | ------------- | ---------- |
| `success` | The sealed result redeemed. | Use `humanConfidence` and `humanConfidenceSource`. |
| `expired` | The sealed result was not redeemed in time. | Redeem it within 10 seconds of it being made. |
| `replayed` | The sealed result had already been redeemed. | Each sealed result redeems once, so get a new one from the page. |
| `unreadable` | The cloud could not read the sealed result with the inputs given. | Send it exactly as the page received it, with its transaction and a License Key of the account whose Resource Key made it. |
| `unconfirmed` | The cloud could not complete the redemption. The answer's HTTP status is 503. | Try again. |

Wherever the status isn't `success`, `humanConfidence` is Medium and there is no `humanConfidenceSource`.

Any other answer means the call itself was refused, and holds no `humanConfidence`. The class library raises an error for it. Keep the License Key on your server, and keep it, the sealed result, and the transaction out of your logs.

# Test it

Start one of the servers with your keys and try the following. The addresses are the same whichever server you run.

1. Run `curl -i http://localhost:3000/products/1`. You get the holding page. curl runs no JavaScript, so it never gets further.
2. Run `curl -i http://localhost:3000/api/prices/1`. The response is `403 Forbidden`. Nothing has checked the session yet.
3. Open http://localhost:3000/products/1 in your browser. After a few seconds the browser shows the product page for High, or the challenge page for Medium. When you test on your own computer, expect Medium. On a public server, the same browser normally gets High and the product page.
4. Open the same address in a headless browser, for example with Playwright. The browser reaches `/automated-access`, and the server logs a line that starts `Low:`.

# Find out more

- [Bots and humans](https://51degrees.com/bots-and-humans)
- [How likely is your traffic to be from real humans?](https://51degrees.com/blog/how-to-detect-bot-traffic-and-charge-ai), our post on what each answer means
- [Robots.txt generator](https://51degrees.com/robots-txt)
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Derived%7CHuman%20Detection)
- @ref HumanConfidence_Overview
- @ref Services_Cloud_ResourceKeys
- @ref HumanConfidence_Analytics

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
