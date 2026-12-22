@page Services_Cloud_HumanConfidence Deploy Human Confidence with the cloud

This guide puts a gate in front of the pages you choose. Before your server sends one of them, it gets Human Confidence for the visitor from the 51Degrees cloud and decides what to send. The worked example gates a retailer's product pages and price API, and the same gate suits a publisher's articles, a listing site's search results, a sign-up form, or any API that serves one person at a time.

You'll need one server file in Node.js, PHP, or Python, plus two keys, a Resource Key for the page and a License Key for the server. The License Key has to be valid for Human Confidence. A free License Key won't work, because Human Confidence starts at Pro. There's no 51Degrees package to install on the server.

You can do this two ways. Use the first, in step 1, which works on almost any host. In that route the page runs the 51Degrees script and your server redeems what the script returns. The second is for hosts whose edge reports the visitor's JA4 and HTTP/2 settings, and it's described after step 1.

If you'd rather see how much of your traffic is people before you change what anyone gets, start with @ref HumanConfidence_Analytics.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

# How it works

1. When a visitor first asks for a protected page, your server sends a short holding page instead. The holding page loads the 51Degrees script with your Resource Key, which gives it a sealed value. The server makes a random value for each session, and the script request carries it, so the sealed value belongs to that session. The page posts the sealed value to your server and reloads.
2. Your server redeems the sealed value with the cloud, using your License Key, and sends the session's value with it. A sealed value made for another session doesn't redeem. Human Confidence comes back as High, Medium, or Low. The License Key stays on your server and never goes in a page.
3. The server keeps the answer in the session for 30 minutes.
4. The server serves the page for High. In the examples Medium goes to a challenge and Low to a page about licensing your data, which you change to suit your site. The decision is made on the server, and only a value the cloud redeems counts.

# Step 1. Check the visitor in the page and decide on your server

First, [create a Resource Key from this link](https://51degrees.com/configure/AQRVdgJ-fPDE5gU130g). It opens with the properties Human Confidence needs already ticked. Add the License Key from your plan. See @ref Services_Cloud_ResourceKeys for more. The key sits in your holding page where anyone can read it, so limit it to your own domains. Otherwise someone else could use it and spend your requests.

1. The first time a session asks for a protected page, the server sends a holding page with `Cache-Control: no-store`. The server also makes a random value for the session and keeps it in the session. The page loads `https://cloud.51degrees.com/api/v4/RESOURCE_KEY.js?transaction=VALUE`, with your Resource Key in place of `RESOURCE_KEY` and the session's value in place of `VALUE`. When the script completes, the page posts `derived.humanconfidence`, the sealed value, to `/human-check` on your server as `humanconfidence`, and reloads. If the script hasn't completed after 10 seconds, the page posts an empty value and reloads.
2. The server takes the session's value out of the session, so it's used once, and posts it as `transaction` with the sealed value as `sealedResult` to `%https://cloud.51degrees.com/api/v4/hc/redeem`, with your License Key in the `X-51D-License-Key` header. A JSON answer whose `status` is `success` gives `humanConfidence`, which is High, Medium, or Low. A sealed value made for another session doesn't redeem, and counts as Medium. The server keeps the answer in the session for 30 minutes.
3. Every later request for a protected page or API uses the kept value. When it's more than 30 minutes old, a page sends the holding page again, and the API refuses the call.

It's fine for the Resource Key to be in a page, because that's what it's made for. The License Key is different. It goes in a request header and stays on your server, so don't put it in a URL or in a page. The examples read both keys from the `RESOURCE_KEY` and `LICENSE_KEY` environment variables.

Things to check when you adapt the code:

- The server takes a sealed value of up to 16384 bytes. It doesn't send a larger one to the cloud, and counts the visitor as Medium. It treats an empty value the same way. A sealed value from a session that has no random value is never sent either, and counts as Medium.
- Unless the cloud gives a JSON answer with `status` set to `success`, the visitor counts as Medium. An error status counts as Medium too, and so does an answer that isn't JSON.
- When the cloud can't be reached, or takes more than 2 seconds to answer, the server lets the visitor through for that one page. It checks again on the next request.
- The example price API only answers sessions that are High, so it refuses calls until a check has worked.

@startsnippets
@showsnippet{node,Node.js}
@showsnippet{php,PHP}
@showsnippet{python,Python}
@defaultsnippet{Choose a language to see the server code.}
@startsnippet{node}
This uses Express and needs Node.js 18 or later. Save it as `server.mjs`, then run these two commands. The second command creates a fresh random session secret every time you run it. Keep that secret to yourself, as anyone who knows it can forge a session.

```bash
npm install express express-session
RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY SESSION_SECRET=$(node -e "console.log(require('crypto').randomBytes(32).toString('hex'))") node server.mjs
```

```js
// A Human Confidence gate for Express.
import { randomBytes } from 'node:crypto';
import express from 'express';
import session from 'express-session';

const CLOUD = 'https://cloud.51degrees.com/api/v4/';
const LICENSE = process.env.LICENSE_KEY; // stays on the server
const RESOURCE = process.env.RESOURCE_KEY ?? ''; // goes in the holding page
const KEEP_MS = 30 * 60 * 1000; // check again after 30 minutes
const TIMEOUT_MS = 2000; // 2 second limit, so a slow cloud cannot hang the website
const MAX_SEALED = 16384; // larger than any sealed value, never sent

// Calls the cloud. Returns the JSON answer, or undefined for an error status
// or an answer that isn't JSON. Throws only if the cloud can't be reached or
// doesn't answer in time.
async function cloud(path, options = {}) {
  const response = await fetch(CLOUD + path,
    { ...options, signal: AbortSignal.timeout(TIMEOUT_MS) });
  const text = await response.text();
  if (!response.ok) return undefined;
  try {
    return JSON.parse(text);
  } catch {
    return undefined;
  }
}

// The page an unchecked session gets. It loads the 51Degrees script with the
// Resource Key and the session's transaction value, posts the sealed value to
// /human-check, and reloads.
const holdingPage = (transaction) => `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>One moment</title></head>
<body><p>One moment, please.</p>
<script src="https://cloud.51degrees.com/api/v4/${encodeURIComponent(RESOURCE)}.js?transaction=${encodeURIComponent(transaction)}"></script>
<script>
var sent = false;
function send(value) {
  if (sent) return;
  sent = true;
  fetch('/human-check', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: 'humanconfidence=' + encodeURIComponent(value || '')
  }).finally(function () { location.reload(); });
}
// If the script hasn't completed after 10 seconds, carry on without it.
setTimeout(function () { send(''); }, 10000);
if (typeof fod !== 'undefined') {
  fod.complete(function (data) {
    send(data.derived && data.derived.humanconfidence);
  });
}
</script></body></html>`;

// Redeems a sealed value with the cloud, for the session's transaction value.
// Returns High, Medium, or Low. Throws only if the cloud can't be reached or
// doesn't answer in time.
async function redeem(sealed, transaction) {
  // An empty or oversized value is never sent, and counts as Medium. So is a
  // value from a session with no transaction, which can't be tied to it.
  if (!sealed || Buffer.byteLength(sealed) > MAX_SEALED) return 'Medium';
  if (typeof transaction !== 'string' || !transaction) return 'Medium';
  const json = await cloud('hc/redeem', {
    method: 'POST',
    // The License Key goes in a header, never the URL or the page.
    headers: { 'X-51D-License-Key': LICENSE },
    // The cloud redeems the value only for the transaction it was made for.
    body: new URLSearchParams({ sealedResult: sealed, transaction })
  });
  return json?.status === 'success' ? json.humanConfidence : 'Medium';
}

// The session's answer, if it's still fresh. Otherwise undefined, and the
// session counts as unchecked.
function checked(req) {
  const human = req.session.human;
  // An answer counts only for the IP address it was given for.
  return human && human.until > Date.now() && human.ip === req.ip ?
    human : undefined;
}

const app = express();
// Behind a load balancer or CDN, uncomment this so req.ip is the visitor.
// app.set('trust proxy', 1);
// The secret signs the session cookie, so a short or missing one would let a
// visitor forge a session.
const SECRET = process.env.SESSION_SECRET ?? '';
if (SECRET.length < 32) {
  throw new Error('Set SESSION_SECRET to a private random value of 32 or more characters.');
}
app.use(session({
  secret: SECRET, resave: false, saveUninitialized: false
}));

// The holding page posts the sealed value here.
app.post('/human-check', express.urlencoded({ extended: false, limit: '64kb' }),
  async (req, res) => {
    const sealed = typeof req.body.humanconfidence === 'string' ?
      req.body.humanconfidence : '';
    // Take the transaction value out of the session, so it's used once.
    const transaction = req.session.transaction;
    delete req.session.transaction;
    try {
      const answer = await redeem(sealed, transaction);
      if (answer === 'Low') console.log('Low:', req.ip, req.get('user-agent'));
      req.session.human = { answer, until: Date.now() + KEEP_MS, ip: req.ip };
    } catch (error) {
      // The cloud could not answer. Let the visitor through for the next
      // page, and check again after that.
      console.error('51Degrees:', error.message);
      req.session.pass = true;
    }
    res.sendStatus(204);
  });

// Pages for people. Unchecked sessions get the holding page first.
function humansOnly(req, res, next) {
  if (req.session.pass) {
    delete req.session.pass;
    return next();
  }
  const human = checked(req);
  if (!human) {
    // A random value ties the sealed value the page gets to this session.
    req.session.transaction ??= randomBytes(32).toString('hex');
    return res.set('Cache-Control', 'no-store')
      .send(holdingPage(req.session.transaction));
  }
  if (human.answer === 'High') return next();
  if (human.answer === 'Low') return res.redirect('/automated-access');
  res.redirect('/challenge'); // Medium, or anything else
}

// APIs answer only sessions the gate has let in.
function humansOnlyApi(req, res, next) {
  if (checked(req)?.answer === 'High') return next();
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
This needs PHP 8 or later. There's no session secret to set, because PHP keeps the session on the server. Save it as `index.php`, then run this command to try it with the server built into PHP.

```bash
RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY php -S localhost:3000 index.php
```

```php
<?php
// A Human Confidence gate for PHP.
const CLOUD = 'https://cloud.51degrees.com/api/v4/';
const KEEP_SECONDS = 30 * 60; // check again after 30 minutes
const TIMEOUT_SECONDS = 2; // 2 second limit, so a slow cloud cannot hang the website
const MAX_SEALED = 16384; // larger than any sealed value, never sent

// PHP keeps the session on the server. The cookie holds only its ID.
session_start();

// Calls the cloud. Returns the JSON answer, or [] for an error status or an
// answer that isn't JSON. Returns null only if the cloud can't be reached or
// doesn't answer in time.
function cloud(string $path, array $http = []): ?array
{
    $http['timeout'] = TIMEOUT_SECONDS;
    $http['ignore_errors'] = true; // read an error answer instead of failing
    $body = @file_get_contents(CLOUD . $path, false,
        stream_context_create(['http' => $http]));
    if ($body === false) {
        error_log('51Degrees: ' . (error_get_last()['message'] ?? 'no answer'));
        return null;
    }
    if (!preg_match('{^HTTP/\S+ 2\d\d}', $http_response_header[0] ?? '')) {
        return [];
    }
    $json = json_decode($body, true);
    return is_array($json) ? $json : [];
}

// The page an unchecked session gets. It loads the 51Degrees script with the
// Resource Key and the session's transaction value, posts the sealed value to
// /human-check, and reloads.
function holding_page(string $transaction): void
{
    header('Cache-Control: no-store');
    $resource = htmlspecialchars(rawurlencode((string) getenv('RESOURCE_KEY')));
    $transaction = htmlspecialchars(rawurlencode($transaction));
    echo <<<HTML
<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>One moment</title></head>
<body><p>One moment, please.</p>
<script src="https://cloud.51degrees.com/api/v4/{$resource}.js?transaction={$transaction}"></script>
<script>
var sent = false;
function send(value) {
  if (sent) return;
  sent = true;
  fetch('/human-check', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: 'humanconfidence=' + encodeURIComponent(value || '')
  }).finally(function () { location.reload(); });
}
// If the script hasn't completed after 10 seconds, carry on without it.
setTimeout(function () { send(''); }, 10000);
if (typeof fod !== 'undefined') {
  fod.complete(function (data) {
    send(data.derived && data.derived.humanconfidence);
  });
}
</script></body></html>
HTML;
    exit;
}

// Redeems a sealed value with the cloud, for the session's transaction value.
// Returns High, Medium, or Low, or null if the cloud can't be reached or
// doesn't answer in time.
function redeem(string $sealed, string $transaction): ?string
{
    // An empty or oversized value is never sent, and counts as Medium. So is a
    // value from a session with no transaction, which can't be tied to it.
    if ($sealed === '' || strlen($sealed) > MAX_SEALED || $transaction === '') {
        return 'Medium';
    }
    $json = cloud('hc/redeem', [
        'method' => 'POST',
        // The License Key goes in a header, never the URL or the page.
        'header' => "Content-Type: application/x-www-form-urlencoded\r\n"
            . 'X-51D-License-Key: ' . getenv('LICENSE_KEY'),
        // The cloud redeems the value only for the transaction it was made for.
        'content' => http_build_query(['sealedResult' => $sealed,
            'transaction' => $transaction]),
    ]);
    if ($json === null) {
        return null;
    }
    if (($json['status'] ?? null) !== 'success') {
        return 'Medium';
    }
    return is_string($json['humanConfidence'] ?? null)
        ? $json['humanConfidence'] : 'Medium';
}

// The holding page posts the sealed value here.
function human_check(): void
{
    $sealed = $_POST['humanconfidence'] ?? '';
    // Take the transaction value out of the session, so it's used once.
    $transaction = $_SESSION['transaction'] ?? '';
    unset($_SESSION['transaction']);
    $answer = redeem(is_string($sealed) ? $sealed : '',
        is_string($transaction) ? $transaction : '');
    if ($answer === null) {
        // The cloud could not answer. Let the visitor through for the next
        // page, and check again after that.
        $_SESSION['pass'] = true;
    } else {
        if ($answer === 'Low') {
            error_log("Low: {$_SERVER['REMOTE_ADDR']} "
                . ($_SERVER['HTTP_USER_AGENT'] ?? ''));
        }
        $_SESSION['human'] = ['answer' => $answer,
            'until' => time() + KEEP_SECONDS,
            'ip' => $_SERVER['REMOTE_ADDR']];
    }
    http_response_code(204);
}

// The session's answer, if it's still fresh. Otherwise null, and the session
// counts as unchecked.
function checked(): ?array
{
    $human = $_SESSION['human'] ?? null;
    // An answer counts only for the IP address it was given for.
    if ($human === null || $human['until'] < time()
        || ($human['ip'] ?? null) !== $_SERVER['REMOTE_ADDR']) {
        return null;
    }
    return $human;
}

// Pages for people. Unchecked sessions get the holding page first.
function humans_only(): void
{
    if (!empty($_SESSION['pass'])) {
        unset($_SESSION['pass']);
        return;
    }
    $human = checked();
    if ($human === null) {
        // A random value ties the sealed value the page gets to this session.
        $_SESSION['transaction'] ??= bin2hex(random_bytes(32));
        holding_page($_SESSION['transaction']);
    }
    if ($human['answer'] === 'Low') {
        header('Location: /automated-access');
        exit;
    }
    if ($human['answer'] !== 'High') {
        header('Location: /challenge'); // Medium, or anything else
        exit;
    }
}

// APIs answer only sessions the gate has let in.
function humans_only_api(): void
{
    if ((checked()['answer'] ?? null) !== 'High') {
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
This uses Flask and needs Python 3.9 or later. Save it as `app.py`, then run these two commands. The second command creates a fresh random secret every time you run it. Flask stores the session in the visitor's cookie and signs it with this secret, so keep the secret private. Anyone who knows the secret can forge a session.

```bash
pip install flask
RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY SECRET_KEY=$(python -c "import secrets; print(secrets.token_hex(32))") python app.py
```

```python
# A Human Confidence gate for Flask.
import functools
import json
import os
import secrets
import time
import urllib.error
import urllib.parse
import urllib.request

from flask import Flask, abort, redirect, request, session

CLOUD = 'https://cloud.51degrees.com/api/v4/'
LICENSE = os.environ['LICENSE_KEY']  # stays on the server
RESOURCE = os.environ.get('RESOURCE_KEY', '')  # goes in the holding page
KEEP_SECONDS = 30 * 60  # check again after 30 minutes
TIMEOUT_SECONDS = 2  # 2 second limit, so a slow cloud cannot hang the website
MAX_SEALED = 16384  # larger than any sealed value, never sent

# The page an unchecked session gets. It loads the 51Degrees script with the
# Resource Key and the session's transaction value, posts the sealed value to
# /human-check, and reloads.
HOLDING_PAGE = '''<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>One moment</title></head>
<body><p>One moment, please.</p>
<script src="SCRIPT_URL"></script>
<script>
var sent = false;
function send(value) {
  if (sent) return;
  sent = true;
  fetch('/human-check', {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: 'humanconfidence=' + encodeURIComponent(value || '')
  }).finally(function () { location.reload(); });
}
// If the script hasn't completed after 10 seconds, carry on without it.
setTimeout(function () { send(''); }, 10000);
if (typeof fod !== 'undefined') {
  fod.complete(function (data) {
    send(data.derived && data.derived.humanconfidence);
  });
}
</script></body></html>'''


def holding_page(transaction):
    """The holding page, with the session's transaction value in the
    script URL."""
    script = (CLOUD + urllib.parse.quote(RESOURCE) + '.js?transaction='
              + urllib.parse.quote(transaction, safe=''))
    return HOLDING_PAGE.replace('SCRIPT_URL', script)


app = Flask(__name__)
# The secret signs the session cookie, so a short or missing one would let a
# visitor forge a session.
SECRET = os.environ.get('SECRET_KEY', '')
if len(SECRET) < 32:
    raise SystemExit('Set SECRET_KEY to a private random value of 32 or more characters.')
app.secret_key = SECRET
# Behind a load balancer or CDN, uncomment these so remote_addr is the visitor.
# from werkzeug.middleware.proxy_fix import ProxyFix
# app.wsgi_app = ProxyFix(app.wsgi_app, x_for=1)


def cloud(path, body=None, headers=None):
    """Calls the cloud. Returns the JSON answer, or None for an error status
    or an answer that isn't JSON. Raises OSError if the cloud can't be
    reached, doesn't answer in time, or drops the connection."""
    call = urllib.request.Request(CLOUD + path, body, headers or {})
    try:
        with urllib.request.urlopen(call, timeout=TIMEOUT_SECONDS) as response:
            text = response.read()
    except urllib.error.HTTPError:
        return None  # the cloud answered with an error status
    try:
        return json.loads(text)
    except ValueError:
        return None


def redeem(sealed, transaction):
    """Redeems a sealed value with the cloud, for the session's transaction
    value. Returns High, Medium, or Low. Raises OSError if the cloud can't be
    reached or doesn't answer in time."""
    # An empty or oversized value is never sent, and counts as Medium. So is a
    # value from a session with no transaction, which can't be tied to it.
    if not sealed or len(sealed.encode()) > MAX_SEALED:
        return 'Medium'
    if not isinstance(transaction, str) or not transaction:
        return 'Medium'
    # The cloud redeems the value only for the transaction it was made for.
    body = urllib.parse.urlencode({'sealedResult': sealed,
                                   'transaction': transaction}).encode()
    # The License Key goes in a header, never the URL or the page.
    result = cloud('hc/redeem', body, {'X-51D-License-Key': LICENSE})
    if isinstance(result, dict) and result.get('status') == 'success':
        return result.get('humanConfidence') or 'Medium'
    return 'Medium'


@app.post('/human-check')
def human_check():
    """The holding page posts the sealed value here."""
    # Take the transaction value out of the session, so it's used once.
    transaction = session.pop('transaction', None)
    try:
        answer = redeem(request.form.get('humanconfidence', ''), transaction)
    except OSError as error:
        # The cloud could not answer. Let the visitor through for the next
        # page, and check again after that.
        app.logger.error('51Degrees: %s', error)
        # The session is in the visitor's cookie, which they can send again,
        # so the pass lasts 10 seconds and holds only for this IP address.
        session['pass'] = {'until': time.time() + 10,
                           'ip': request.remote_addr}
        return '', 204
    if answer == 'Low':
        app.logger.warning('Low: %s %s', request.remote_addr,
                           request.user_agent)
    session['human'] = {'answer': answer,
                        'until': time.time() + KEEP_SECONDS,
                        'ip': request.remote_addr}
    return '', 204


def checked():
    """The session's answer, if it's still fresh. Otherwise None, and the
    session counts as unchecked."""
    human = session.get('human')
    # An answer counts only for the IP address it was given for.
    if (human and human['until'] > time.time()
            and human.get('ip') == request.remote_addr):
        return human
    return None


def humans_only(view):
    """Pages for people. Unchecked sessions get the holding page first."""
    @functools.wraps(view)
    def gated(*args, **kwargs):
        # A pass counts once, while it's fresh, for the IP address it was
        # given for.
        allowed = session.pop('pass', None)
        if (isinstance(allowed, dict) and allowed.get('until', 0) > time.time()
                and allowed.get('ip') == request.remote_addr):
            return view(*args, **kwargs)
        human = checked()
        if human is None:
            # A random value ties the sealed value the page gets to this
            # session.
            if not session.get('transaction'):
                session['transaction'] = secrets.token_urlsafe(32)
            return (holding_page(session['transaction']), 200,
                    {'Cache-Control': 'no-store'})
        if human['answer'] == 'High':
            return view(*args, **kwargs)
        if human['answer'] == 'Low':
            return redirect('/automated-access')
        return redirect('/challenge')  # Medium, or anything else
    return gated


def humans_only_api(view):
    """APIs answer only sessions the gate has let in."""
    @functools.wraps(view)
    def gated(*args, **kwargs):
        human = checked()
        if human and human.get('answer') == 'High':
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

# Step 2. Decide what each value gets

| Value | What it means | Pages | APIs |
| ------ | ------------- | ----- | ---- |
| High | High confidence that a person is reading the page. | Show the page. | Answer the call. |
| Medium | It could be a person or a script. | Challenge with a CAPTCHA, a sign-in, or a notice, [like ours](https://51degrees.com/suspicious). | Refuse with `403` until the visitor passes the challenge. |
| Low | Almost certainly no person is reading it. | Send the visitor to a page that says how to license your content or data, [like ours](https://51degrees.com/ai-notice), and log the visit. | Refuse with `403` and log the call. |
| No value | It couldn't be worked out. The response says why. | Treat it as Medium. | Refuse with `403`. |

A Low visit is almost always software, so you can serve it something made for software rather than a page made for people. The examples refuse it, and these are the other treatments websites use, alone or together:

- **The page without what you sell.** A retailer serves the product page without prices and stock, a listing site answers a search with no contact details, and a publisher serves the first paragraph of the article.
- **Content for machines.** Serve the same content as Markdown or plain text instead of HTML, with no navigation, scripts, or ads, so software gets what it came for cheaply and your page for people stays as it is.
- **Your license terms.** Serve the terms the software has to accept to use your content, with a way to get a license. Ours is [the AI notice](https://51degrees.com/ai-notice). The Movement for an Open Web's [Search Only Contract](https://m4ow.uk/socw/3.txt) is a published set of terms any website can adopt, and the [robots.txt generator](https://51degrees.com/robots-txt) writes a robots.txt that cites it.
- **No ads.** Leave the ad slots empty, so nobody pays to show an ad to a script.
- **A block.** Refuse with `403`, as the example API does, and log the visit.

Whatever Low gets, send Medium somewhere a person can prove themselves, and let the search engines you want through by name.

The examples send Medium, and no value, to `/challenge` and Low to `/automated-access`, and the example price API refuses every session that is not High. Replace those two pages with your own. When a visitor passes your challenge, set the cached value to High so they can carry on.

The gate treats search engine crawlers like any other visitor. If your product pages must appear in search results, let genuine search engine crawlers skip the gate. [Google](https://developers.google.com/crawling/docs/crawlers-fetchers/verify-google-requests) and [Bing](https://www.bing.com/webmasters/help/how-to-verify-bingbot-3905dc26) explain how to check that a crawler really is theirs.

# If your edge can measure JA4, HTTP/2 and the IP address

Use this route only if your host's TLS terminator or load balancer reports the visitor's JA4 and HTTP/2 settings. Most don't, in which case stay with step 1. This route has no holding page. Your server sends what it measures to the cloud, and Human Confidence comes straight back. From there your server decides what each value gets, as in step 2.

1. When a session first asks for a protected page, the server asks the cloud. It posts a form to `%https://cloud.51degrees.com/api/v4/json`. The form holds your License Key as `license`, `values=derived.humanconfidence,derived.humanconfidencesource`, the visitor's headers, the visitor's JA4 as `ja4`, the visitor's HTTP/2 settings as `h2`, and the visitor's IP address as `client-ip`. The server reads `derived.humanconfidence` from the JSON response and caches it in the session, along with the visitor's IP address, JA4, and HTTP/2 settings.
2. Later requests for a protected page or API use the cached value for as long as the IP address, JA4, and HTTP/2 settings all match. If one of them is different, the session counts as unchecked. When that happens a page asks the cloud again, and the API refuses the call.

On this route your server sends the License Key in the form body, and the key stays on your server. Don't put the License Key in the URL or in a page. The examples take it from the `LICENSE_KEY` environment variable.

Your server has to give the cloud the visitor's JA4 and HTTP/2 settings (`h2`), as reported by your TLS terminator or load balancer, together with the visitor's IP address. Without those, the answer comes back with no value and the examples treat the visitor as Medium. The examples look for JA4 and `h2` in the request headers that the `JA4_HEADER` and `H2_HEADER` environment variables name. If yours reports them some other way, change the code at the point where the examples read them.

Things to check when you adapt the code:

- The server sends only the headers the cloud uses, as the 51Degrees SDKs do. Their names are the entries starting `header.` in the list at https://cloud.51degrees.com/api/v4/evidencekeys. Other headers, such as `Authorization`, stay on your server. The Node.js and Python examples read that list on their first check and keep it. The PHP example reads it on every check, because PHP keeps nothing between requests, so cache it if you check often.
- A visitor can set `protocol`, `id.usage`, `id.email`, `id.salt`, `signature`, `signature-input`, and `signature-agent` to anything, so the server drops them once it has copied the headers. `protocol` describes the connection, and only your server knows that. Only send the `signature` headers if your own server verifies Web Bot Auth. The examples don't.
- The server sets `client-ip` last. A visitor's own `Client-IP` header can't then replace the address. If your site sits behind a load balancer or a CDN, make sure the address is the visitor's and not the load balancer's. Each example has a comment where this matters.
- Node.js writes IPv4 addresses in the form `::ffff:203.0.113.7`. The Node.js code removes the `::ffff:` part before sending the address.
- Make sure the headers that `JA4_HEADER` and `H2_HEADER` name come from your TLS terminator or load balancer, and that it replaces any the visitor sends. If it doesn't, a visitor could send their own. The examples also drop any `ja4` or `h2` header from the visitor before they add those values.

If the cloud can't be reached or takes longer than 2 seconds to answer a request, the server lets the visitor through for that page and asks again on the next request. A check that also reads the evidence key list makes two requests, each with its own 2 second limit. When the cloud does answer but sends an error status, something that isn't JSON, or no value, the visitor gets your challenge (step 2). The server also skips the cloud when the visitor's headers are larger than any browser sends, and the visitor gets your challenge. The example price API only answers sessions that are High, so it refuses calls until a check has worked.


@startsnippets
@showsnippet{node,Node.js}
@showsnippet{php,PHP}
@showsnippet{python,Python}
@defaultsnippet{Choose a language to see the server code.}
@startsnippet{node}
This uses Express and needs Node.js 18 or later. Save it as `server.mjs`, then run these two commands. The second command creates a fresh random session secret every time you run it. Keep that secret to yourself, as anyone who knows it can forge a session.

```bash
npm install express express-session
LICENSE_KEY=YOUR_LICENSE_KEY SESSION_SECRET=$(node -e "console.log(require('crypto').randomBytes(32).toString('hex'))") node server.mjs
```

```js
// A Human Confidence gate for Express.
import express from 'express';
import session from 'express-session';

const CLOUD = 'https://cloud.51degrees.com/api/v4/';
const LICENSE = process.env.LICENSE_KEY; // stays on the server
// The request headers your TLS terminator or load balancer puts the visitor's
// JA4 and HTTP/2 settings in. Without them the answer has no value.
const JA4_HEADER = process.env.JA4_HEADER;
const H2_HEADER = process.env.H2_HEADER;
const VALUES = 'derived.humanconfidence,derived.humanconfidencesource';
const KEEP_MS = 30 * 60 * 1000; // ask the cloud again after 30 minutes
const TIMEOUT_MS = 2000; // 2 second limit, so a slow cloud cannot hang the website
// Headers on the cloud's list that a visitor can set to anything. They are
// never sent. protocol describes the connection, which only the server knows.
// Send the signature headers only if your server verifies Web Bot Auth.
const DROPPED = ['protocol', 'id.usage', 'id.email', 'id.salt',
  'signature', 'signature-input', 'signature-agent'];

// Calls the cloud. Returns the JSON answer, or undefined for an error status
// or an answer that isn't JSON. Throws only if the cloud can't be reached or
// doesn't answer in time.
async function cloud(path, options = {}) {
  const response = await fetch(CLOUD + path,
    { ...options, signal: AbortSignal.timeout(TIMEOUT_MS) });
  const text = await response.text();
  if (!response.ok) return undefined;
  try {
    return JSON.parse(text);
  } catch {
    return undefined;
  }
}

// The request headers the cloud uses, read on the first check and kept.
// Only these are sent.
let headerNames;
async function cloudHeaders() {
  if (!headerNames) {
    const keys = await cloud('evidencekeys');
    if (!Array.isArray(keys)) return undefined;
    headerNames = new Set(keys
      .filter((key) => typeof key === 'string' && key.startsWith('header.'))
      .map((key) => key.slice(7).toLowerCase()));
  }
  return headerNames;
}

// The visitor's IP address, JA4, and HTTP/2 settings, as your server sees
// them.
function visitor(req) {
  return {
    ip: req.ip.replace(/^::ffff:/, ''), // Node writes IPv4 as ::ffff:a.b.c.d
    ja4: (JA4_HEADER && req.get(JA4_HEADER)) || null,
    h2: (H2_HEADER && req.get(H2_HEADER)) || null
  };
}

// Asks the cloud for the visitor's Human Confidence. Returns the answer to
// keep in the session, or undefined if the cloud can't be reached or doesn't
// answer in time.
async function humanCheck(req) {
  const { ip, ja4, h2 } = visitor(req);
  let answer = 'Medium'; // for an error status or an answer that isn't JSON
  try {
    const headers = await cloudHeaders();
    if (headers) {
      const evidence = new URLSearchParams();
      for (const [name, value] of Object.entries(req.headers)) {
        if (headers.has(name)) evidence.set(name, value);
      }
      for (const name of DROPPED) evidence.delete(name);
      // Only your TLS terminator's values count, never ones the visitor sends.
      evidence.delete('ja4');
      evidence.delete('h2');
      if (ja4) evidence.set('ja4', ja4);
      if (h2) evidence.set('h2', h2);
      // The License Key goes in the body, never the URL.
      evidence.set('license', LICENSE);
      evidence.set('values', VALUES);
      evidence.set('client-ip', ip); // set last, so no header can replace it
      const body = evidence.toString();
      // Larger than any browser sends. Never forwarded, treated as Medium.
      const json = body.length <= 16384 ?
        await cloud('json', { method: 'POST', body: evidence }) : undefined;
      answer = json?.derived?.humanconfidence ?? 'Medium';
    }
  } catch (error) {
    console.error('51Degrees:', error.message);
    return undefined;
  }
  if (answer === 'Low') console.log('Low:', ip, req.get('user-agent'));
  return { answer, until: Date.now() + KEEP_MS, ip, ja4, h2 };
}

// The session's answer, if it's still fresh and was given for this IP address,
// JA4, and HTTP/2 settings. Otherwise undefined, and the session counts as
// unchecked.
function checked(req) {
  const human = req.session.human;
  const { ip, ja4, h2 } = visitor(req);
  if (human && human.until > Date.now() && human.ip === ip &&
      human.ja4 === ja4 && human.h2 === h2) return human;
  return undefined;
}

const app = express();
// Behind a load balancer or CDN, uncomment this so req.ip is the visitor.
// app.set('trust proxy', 1);
// The secret signs the session cookie, so a short or missing one would let a
// visitor forge a session.
const SECRET = process.env.SESSION_SECRET ?? '';
if (SECRET.length < 32) {
  throw new Error('Set SESSION_SECRET to a private random value of 32 or more characters.');
}
app.use(session({
  secret: SECRET, resave: false, saveUninitialized: false
}));

// Pages for people. Unchecked sessions are checked first.
async function humansOnly(req, res, next) {
  let human = checked(req);
  if (!human) {
    human = await humanCheck(req);
    // The cloud could not answer. Let the visitor through for this page, and
    // ask again on the next request.
    if (!human) return next();
    req.session.human = human;
  }
  if (human.answer === 'High') return next();
  if (human.answer === 'Low') return res.redirect('/automated-access');
  res.redirect('/challenge'); // Medium, or no value
}

// APIs answer only sessions the gate has let in.
function humansOnlyApi(req, res, next) {
  if (checked(req)?.answer === 'High') return next();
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
This needs PHP 8 or later. Save it as `index.php`, then run this command to try it with the server built into PHP.

```bash
LICENSE_KEY=YOUR_LICENSE_KEY php -S localhost:3000 index.php
```

```php
<?php
// A Human Confidence gate for PHP.
const CLOUD = 'https://cloud.51degrees.com/api/v4/';
const KEEP_SECONDS = 30 * 60; // ask the cloud again after 30 minutes
const TIMEOUT_SECONDS = 2; // 2 second limit, so a slow cloud cannot hang the website
const VALUES = 'derived.humanconfidence,derived.humanconfidencesource';

session_start();

// Calls the cloud. Returns the JSON answer, or [] for an error status or an
// answer that isn't JSON. Returns null only if the cloud can't be reached or
// doesn't answer in time.
function cloud(string $path, array $http = []): ?array
{
    $http['timeout'] = TIMEOUT_SECONDS;
    $http['ignore_errors'] = true; // read an error answer instead of failing
    $body = @file_get_contents(CLOUD . $path, false,
        stream_context_create(['http' => $http]));
    if ($body === false) {
        error_log('51Degrees: ' . (error_get_last()['message'] ?? 'no answer'));
        return null;
    }
    if (!preg_match('{^HTTP/\S+ 2\d\d}', $http_response_header[0] ?? '')) {
        return [];
    }
    $json = json_decode($body, true);
    return is_array($json) ? $json : [];
}

// The visitor's IP address, JA4, and HTTP/2 settings, as your server sees
// them.
function visitor(): array
{
    // Behind a load balancer or CDN, use the visitor's address it passes on,
    // not REMOTE_ADDR.
    $ip = preg_replace('/^::ffff:/', '', $_SERVER['REMOTE_ADDR']);
    $header = strtolower((string) getenv('JA4_HEADER'));
    $request = array_change_key_case(getallheaders());
    $ja4 = $header !== '' ? ($request[$header] ?? null) : null;
    $h2Header = strtolower((string) getenv('H2_HEADER'));
    $h2 = $h2Header !== '' ? ($request[$h2Header] ?? null) : null;
    return [$ip, $ja4, $h2];
}

// Asks the cloud for the visitor's Human Confidence. Returns the answer to
// keep in the session, or null if the cloud can't be reached or doesn't
// answer in time.
function human_check(): ?array
{
    [$ip, $ja4, $h2] = visitor();
    $answer = 'Medium'; // for an error status or an answer that isn't JSON
    $keys = cloud('evidencekeys');
    if ($keys === null) {
        return null;
    }
    // The request headers the cloud uses. Only these are sent.
    $headers = [];
    foreach ($keys as $key) {
        if (is_string($key) && str_starts_with($key, 'header.')) {
            $headers[strtolower(substr($key, 7))] = true;
        }
    }
    if ($headers !== []) {
        $request = array_change_key_case(getallheaders());
        $evidence = [];
        foreach ($request as $name => $value) {
            if (isset($headers[$name])) {
                $evidence[$name] = $value;
            }
        }
        // Headers on the cloud's list that a visitor can set to anything.
        // They are never sent. protocol describes the connection, which only
        // the server knows. Send the signature headers only if your server
        // verifies Web Bot Auth.
        unset($evidence['protocol'], $evidence['id.usage'],
            $evidence['id.email'], $evidence['id.salt'],
            $evidence['signature'], $evidence['signature-input'],
            $evidence['signature-agent']);
        // The visitor's JA4 and HTTP/2 settings, from the request headers
        // your TLS terminator or load balancer puts them in. Without them the
        // answer has no value. Any the visitor sent are dropped first.
        unset($evidence['ja4'], $evidence['h2']);
        if ($ja4 !== null) {
            $evidence['ja4'] = $ja4;
        }
        if ($h2 !== null) {
            $evidence['h2'] = $h2;
        }
        // The License Key goes in the body, never the URL.
        $evidence['license'] = getenv('LICENSE_KEY');
        $evidence['values'] = VALUES;
        $evidence['client-ip'] = $ip; // set last, so no header can replace it
        $content = http_build_query($evidence);
        // Larger than any browser sends. Never forwarded, treated as Medium.
        if (strlen($content) > 16384) {
            $json = [];
        } else {
            $json = cloud('json', [
                'method' => 'POST',
                'header' => 'Content-Type: application/x-www-form-urlencoded',
                'content' => $content,
            ]);
        }
        if ($json === null) {
            return null;
        }
        $answer = $json['derived']['humanconfidence'] ?? 'Medium';
    }
    if ($answer === 'Low') {
        error_log("Low: $ip " . ($_SERVER['HTTP_USER_AGENT'] ?? ''));
    }
    return ['answer' => $answer, 'until' => time() + KEEP_SECONDS,
        'ip' => $ip, 'ja4' => $ja4, 'h2' => $h2];
}

// The session's answer, if it's still fresh and was given for this IP address,
// JA4, and HTTP/2 settings. Otherwise null, and the session counts as
// unchecked.
function checked(): ?array
{
    $human = $_SESSION['human'] ?? null;
    [$ip, $ja4, $h2] = visitor();
    if ($human === null || $human['until'] < time()
        || $human['ip'] !== $ip || $human['ja4'] !== $ja4
        || $human['h2'] !== $h2) {
        return null;
    }
    return $human;
}

// Pages for people. Unchecked sessions are checked first.
function humans_only(): void
{
    $human = checked();
    if ($human === null) {
        $human = human_check();
        if ($human === null) {
            // The cloud could not answer. Let the visitor through for this
            // page, and ask again on the next request.
            return;
        }
        $_SESSION['human'] = $human;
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
    if ((checked()['answer'] ?? null) !== 'High') {
        http_response_code(403);
        exit;
    }
}

$path = parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH);
if (str_starts_with($path, '/products/')) {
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
This uses Flask and needs Python 3.9 or later. Save it as `app.py`, then run these two commands. The second command creates a fresh random secret every time you run it. Flask stores the session in the visitor's cookie and signs it with this secret, so keep the secret private. Anyone who knows the secret can forge a session.

```bash
pip install flask
LICENSE_KEY=YOUR_LICENSE_KEY SECRET_KEY=$(python -c "import secrets; print(secrets.token_hex(32))") python app.py
```

```python
# A Human Confidence gate for Flask.
import functools
import json
import os
import time
import urllib.error
import urllib.parse
import urllib.request

from flask import Flask, abort, redirect, request, session

CLOUD = 'https://cloud.51degrees.com/api/v4/'
LICENSE = os.environ['LICENSE_KEY']  # stays on the server
# The request headers your TLS terminator or load balancer puts the visitor's
# JA4 and HTTP/2 settings in. Without them the answer has no value.
JA4_HEADER = os.environ.get('JA4_HEADER')
H2_HEADER = os.environ.get('H2_HEADER')
VALUES = 'derived.humanconfidence,derived.humanconfidencesource'
KEEP_SECONDS = 30 * 60  # ask the cloud again after 30 minutes
TIMEOUT_SECONDS = 2  # 2 second limit, so a slow cloud cannot hang the website
# Headers on the cloud's list that a visitor can set to anything. They are
# never sent. protocol describes the connection, which only the server knows.
# Send the signature headers only if your server verifies Web Bot Auth.
DROPPED = ('protocol', 'id.usage', 'id.email', 'id.salt',
           'signature', 'signature-input', 'signature-agent')
HEADERS = None  # the request headers the cloud uses, read on the first check

app = Flask(__name__)
# The secret signs the session cookie, so a short or missing one would let a
# visitor forge a session.
SECRET = os.environ.get('SECRET_KEY', '')
if len(SECRET) < 32:
    raise SystemExit('Set SECRET_KEY to a private random value of 32 or more characters.')
app.secret_key = SECRET
# Behind a load balancer or CDN, uncomment these so remote_addr is the visitor.
# from werkzeug.middleware.proxy_fix import ProxyFix
# app.wsgi_app = ProxyFix(app.wsgi_app, x_for=1)


def cloud(path, body=None):
    """Calls the cloud. Returns the JSON answer, or None for an error status
    or an answer that isn't JSON. Raises OSError if the cloud can't be
    reached, doesn't answer in time, or drops the connection."""
    try:
        with urllib.request.urlopen(CLOUD + path, body,
                                    timeout=TIMEOUT_SECONDS) as response:
            text = response.read()
    except urllib.error.HTTPError:
        return None  # the cloud answered with an error status
    try:
        return json.loads(text)
    except ValueError:
        return None


def cloud_headers():
    """The request headers the cloud uses, read once and kept. Only these are
    sent."""
    global HEADERS
    if HEADERS is None:
        keys = cloud('evidencekeys')
        if not isinstance(keys, list):
            return None
        HEADERS = {key[7:].lower() for key in keys
                   if isinstance(key, str) and key.startswith('header.')}
    return HEADERS


def visitor():
    """The visitor's IP address, JA4, and HTTP/2 settings, as your server
    sees them."""
    ip = request.remote_addr.removeprefix('::ffff:')
    ja4 = request.headers.get(JA4_HEADER) if JA4_HEADER else None
    h2 = request.headers.get(H2_HEADER) if H2_HEADER else None
    return ip, ja4, h2


def human_check():
    """Asks the cloud for the visitor's Human Confidence. Returns the answer
    to keep in the session, or None if the cloud can't be reached or doesn't
    answer in time."""
    ip, ja4, h2 = visitor()
    answer = 'Medium'  # for an error status or an answer that isn't JSON
    try:
        headers = cloud_headers()
        if headers is not None:
            evidence = {name.lower(): value
                        for name, value in request.headers.items()
                        if name.lower() in headers}
            for name in DROPPED:
                evidence.pop(name, None)
            # Only your TLS terminator's values count, never ones the visitor
            # sends.
            evidence.pop('ja4', None)
            evidence.pop('h2', None)
            if ja4:
                evidence['ja4'] = ja4
            if h2:
                evidence['h2'] = h2
            # The License Key goes in the body, never the URL.
            evidence['license'] = LICENSE
            evidence['values'] = VALUES
            evidence['client-ip'] = ip  # set last, so no header can replace it
            body = urllib.parse.urlencode(evidence).encode()
            # Larger than any browser sends. Never forwarded, treated as Medium.
            result = cloud('json', body) if len(body) <= 16384 else None
            if isinstance(result, dict) and isinstance(result.get('derived'),
                                                       dict):
                answer = result['derived'].get('humanconfidence') or 'Medium'
    except OSError as error:
        app.logger.error('51Degrees: %s', error)
        return None
    if answer == 'Low':
        app.logger.warning('Low: %s %s', ip, request.user_agent)
    return {'answer': answer, 'until': time.time() + KEEP_SECONDS,
            'ip': ip, 'ja4': ja4, 'h2': h2}


def checked():
    """The session's answer, if it's still fresh and was given for this IP
    address, JA4, and HTTP/2 settings. Otherwise None, and the session
    counts as unchecked."""
    human = session.get('human')
    if (human and human['until'] > time.time()
            and (human.get('ip'), human.get('ja4'),
                 human.get('h2')) == visitor()):
        return human
    return None


def humans_only(view):
    """Pages for people. Unchecked sessions are checked first."""
    @functools.wraps(view)
    def gated(*args, **kwargs):
        human = checked()
        if human is None:
            human = human_check()
            if human is None:
                # The cloud could not answer. Let the visitor through for this
                # page, and ask again on the next request.
                return view(*args, **kwargs)
            session['human'] = human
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
        human = checked()
        if human and human.get('answer') == 'High':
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

# Test it

Start one of the step 1 servers with your keys and try the following. The addresses are the same whichever server you run.

1. Run `curl -i %http://localhost:3000/products/1`. You get the holding page back, with `Cache-Control: no-store`. Because curl doesn't run the script, nothing gets posted to `/human-check`.
2. Run `curl -i %http://localhost:3000/api/prices/1`. The response is `403 Forbidden`. curl didn't send a session cookie, so the session hasn't been checked.
3. Open %http://localhost:3000/products/1 in your browser. Your browser shows the holding page, and the holding page posts the sealed value and reloads. What you see next depends on the answer. With High you get the product page, with Medium the challenge, and with Low `/automated-access`.

On your own computer, the server from the section on JA4, HTTP/2 and the IP address has no TLS terminator to report the visitor's JA4 and HTTP/2 settings. The answer has no value, so every visitor ends up at the challenge. If you want to see High, Medium, and Low with that server, put it behind a TLS terminator or load balancer that reports them, and set `JA4_HEADER` and `H2_HEADER`.

# Find out more

- [Bots and humans](https://51degrees.com/bots-and-humans)
- [How likely is your traffic to be from real humans?](https://51degrees.com/blog/how-to-detect-bot-traffic-and-charge-ai), our post on what each answer means
- [Robots.txt generator](https://51degrees.com/robots-txt)
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Humans%20and%20bots%7CHuman%20Detection)
- @ref HumanConfidence_Analytics

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
