@page HumanConfidence_Quickstart Human Confidence quick start

# Getting started with Human Confidence

Human Confidence comes from the 51Degrees cloud service. It isn't in the on-premise data files.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

## Choose your integration

### Analytics
**Best for:** Finding out how much of your traffic is people before you change anything

**Benefits:**
- **No change for visitors** - People get every page just as they did before, while your server records the value
- **Any analytics tool** - GA4, Matomo, Adobe Analytics or anything else that takes custom dimensions

**Things to consider:**
- **Reports only** - Visitors aren't stopped or challenged
- **A server step** - The browser only ever holds a sealed value, so your server has to redeem it and send Human Confidence on to your analytics
- **JavaScript only** - Crawlers that don't run JavaScript don't fire your tag either

**How the value gets to your analytics:**
1. The 51Degrees script runs on your page and gets Human Confidence as a sealed value, which the page can't read.
2. Your page posts that sealed value to your own server.
3. Your server uses its License Key to redeem the sealed value and gets back High, Medium, or Low. The code is in steps 3 and 4 of the quick start below.
4. It's your server that sends the answer to your analytics tool, and nothing about Human Confidence goes from the browser.

**Guide:** @ref HumanConfidence_Analytics, with @ref Integrations_GoogleAnalytics for GA4

---

### Server
**Best for:** Deciding what each visit gets, for example a product page, an article, a listing, a form, or an API

**Benefits:**
- **Server-side decision** - Your server takes the sealed value from the page, redeems it with its License Key, and makes the decision
- **No SDK needed** - Use the single-file Node.js, PHP, and Python examples to call the cloud over HTTPS

**Things to consider:**
- **Holding page** - A visitor you haven't checked yet waits a moment on a holding page while the script runs
- **Network dependency** - Your server redeems the value once, then caches the answer for 30 minutes. When the cloud can't be reached, or takes more than 2 seconds, the examples let the request through and ask again next time. An error answer from the cloud counts as Medium

**Guide:** @ref Services_Cloud_HumanConfidence

---

## Quick start

1. [Create a Resource Key from this link](https://configure.51degrees.com/AQRVdgJ-fPDE5gU130g). It opens with the properties Human Confidence needs already ticked. Add the License Key from your plan and create the key.
2. Open `https://cloud.51degrees.com/api/v4/YOUR_RESOURCE_KEY.json` in a browser to check the key. Don't expect High, Medium, or Low in `derived.humanconfidence`. It holds a sealed string that the browser can't read.
3. Add the script to a page, with your Resource Key in place of `YOUR_RESOURCE_KEY`. Your server makes a random value for each visitor's session, keeps it in the session, and puts it in the script address as `transaction`, in place of `SESSION_TRANSACTION`. Send that page with `Cache-Control: no-store`, so no cache gives one visitor's value to another, and take the value out of the session when you redeem, so it's used once. When the script finishes, the page sends the sealed value to your own server.
   ```html
   <script src="https://cloud.51degrees.com/api/v4/YOUR_RESOURCE_KEY.js?transaction=SESSION_TRANSACTION"></script>
   <script>
     var fodSent = false;
     fod.complete(function (data) {
       // Send once, even if the values are refreshed later.
       if (fodSent) return;
       fodSent = true;
       // The page only holds a sealed value. Send it to your own server.
       fetch('/human-check', {
         method: 'POST',
         body: new URLSearchParams({ humanconfidence: data.derived.humanconfidence })
       });
     });
   </script>
   ```
4. On your server, redeem the sealed value straight away. Post it as `sealedResult` to `https://cloud.51degrees.com/api/v4/hc/redeem`, and send your License Key either in the `X-51D-License-Key` header or as the `license` form field. Send the session's value as `transaction` too. A sealed value made for another session doesn't redeem with it. Keep the License Key on your server and never put it in a page. The answer is JSON. Its `humanConfidence` is High, Medium, or Low, and its `status` is `success` when the value was redeemed. Any other `status` means the value wasn't redeemed, so treat the answer as Medium. The other values are `expired`, `replayed`, `unreadable`, and `unconfirmed`, which comes with a 503. You can redeem a sealed value once, and only within 10 seconds of it being made. The cloud doesn't always refuse a second try, so don't trust a second `success` for the same value. Your server can then act on the value or send it to your analytics.

   Here's the call in Python, using the `requests` package.
   ```python
   import os
   import requests

   def redeem(sealed_value, transaction):
       # transaction is the value your server put in this session's script
       # address. Without it nothing can redeem, so treat that as Medium.
       if not transaction:
           return 'Medium'
       try:
           answer = requests.post(
               'https://cloud.51degrees.com/api/v4/hc/redeem',
               headers={'X-51D-License-Key': os.environ['LICENSE_KEY']},
               data={'sealedResult': sealed_value, 'transaction': transaction},
               timeout=2)
           result = answer.json()
       except (requests.RequestException, ValueError):
           # No answer, or one that isn't JSON. Treat it as Medium.
           return 'Medium'
       # A value that wasn't redeemed is treated as Medium.
       if result.get('status') == 'success':
           return result.get('humanConfidence') or 'Medium'
       return 'Medium'
   ```

   You don't have to call `hc/redeem` yourself. The 51Did client packages for .NET, Java, Node.js, PHP, Python, and Rust include `HumanConfidenceClient`. You can use that instead, and it gives a `status` too.

---

## Find out more

- @ref HumanConfidence_Overview
- @ref Services_Cloud_ResourceKeys
- @ref PipelineApi_Features_ClientSideEvidence, for how the 51Degrees script works in the browser
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Derived%7CHuman%20Detection)

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
