@page HumanConfidence_Quickstart Human Confidence quick start

# Getting started with Human Confidence

Human Confidence comes from the 51Degrees cloud service. It isn't in the on-premise data files.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

## Choose your integration

### Analytics
**Best for:** Finding out how much of your traffic is people before you change anything

**Benefits:**
- **Any analytics tool** - GA4, Matomo, Adobe Analytics or anything else that takes custom dimensions
- **No holding page** - Visitors see your pages as usual while the script runs

**Things to consider:**
- **Reports only** - Visitors aren't stopped or challenged
- **A server step** - A visit that ran the browser tests carries a sealed result. Your server redeems the sealed result and sends the value to your analytics tool
- **JavaScript only** - Crawlers that don't run JavaScript don't fire your tag either

**Guide:** @ref HumanConfidence_Analytics, with @ref Integrations_GoogleAnalytics for GA4

---

### Server
**Best for:** Deciding what each visit gets, for example a product page, an article, a listing, a form, or an API

**Benefits:**
- **Server-side decision** - Your server gets the value from the cloud, so a browser can't change it
- **No SDK needed** - Use the single-file Node.js, PHP, and Python examples to call the cloud over HTTPS

**Things to consider:**
- **Holding page** - A visitor you haven't checked yet waits a few seconds on a holding page while the script and the browser tests run
- **License Key on the server** - Your server uses it to redeem the sealed result the browser carries
- **Network dependency** - The server calls the cloud once and caches the value for 30 minutes. If the cloud can't be reached, the examples let the request through and try again next time

**Guide:** @ref Services_Cloud_HumanConfidence

---

## Quick start

1. [Create a Resource Key from this link](https://configure.51degrees.com/AQRVdgJ-fPDE5gU130g). It opens with the properties Human Confidence needs already ticked. Check that HumanConfidenceSource is ticked too, and tick it if it isn't. Add the License Key from your plan, leave the domain list empty while you try it on your own computer, and create the key.
2. Open `https://cloud.51degrees.com/api/v4/YOUR_RESOURCE_KEY.json` in a browser to check the key. You should see High, Medium, or Low. The value comes from the request alone at this point, because no browser tests have run, so `humanconfidencesource` is Passive.
   ```json
   "derived": {
     "humanconfidence": "High",
     "humanconfidencesource": "Passive"
   }
   ```
3. Save this as `quickstart.mjs`. It serves one page, which runs the 51Degrees script and posts what the script reports to the server, and the server redeems the sealed result. Run it with Node.js 18 or later, with your Resource Key and the License Key you added to it.
   ```bash
   RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY node quickstart.mjs
   ```
   ```js
   import { createServer } from 'node:http';

   const CLOUD = 'https://cloud.51degrees.com/api/v4/';
   const PAGE = `<!DOCTYPE html>
   <title>Human Confidence quick start</title>
   <script src="${CLOUD}${process.env.RESOURCE_KEY}.js"></script>
   <script>
     var sent = false;
     fod.complete(function (data) {
       if (sent) return;
       sent = true;
       var derived = data.derived || {};
       var body = new URLSearchParams();
       if (derived.humanconfidencesource === 'Active') {
         // The browser tests ran, so humanconfidence is a sealed result.
         // Only the server can redeem it for the value.
         body.set('sealedResult', derived.humanconfidence);
       } else if (derived.humanconfidencesource === 'Passive') {
         // No browser tests ran, so humanconfidence is the value.
         body.set('passive', derived.humanconfidence);
       }
       fetch('/human-confidence', { method: 'POST', body: body });
     });
   </script>`;

   createServer(async (req, res) => {
     if (req.method !== 'POST') {
       res.setHeader('Content-Type', 'text/html');
       return res.end(PAGE);
     }
     let text = '';
     for await (const chunk of req) text += chunk;
     res.statusCode = 204;
     res.end();
     const form = new URLSearchParams(text);
     if (form.has('sealedResult')) {
       try {
         // Redeem once, within 10 seconds. The License Key stays here.
         const response = await fetch(CLOUD + 'hc/redeem', {
           method: 'POST',
           body: new URLSearchParams({
             sealedResult: form.get('sealedResult'),
             license: process.env.LICENSE_KEY
           })
         });
         const answer = await response.json();
         console.log(answer.humanConfidence
           ? `Active: ${answer.humanConfidence} (${answer.status})`
           : `The cloud refused the call with HTTP ${response.status}`);
       } catch (error) {
         console.error('51Degrees:', error.message);
       }
     } else if (form.has('passive')) {
       console.log('Passive:', form.get('passive'));
     } else {
       console.log('No Human Confidence. Check that the Resource Key has ' +
         'HumanConfidence and HumanConfidenceSource.');
     }
   }).listen(3000, () => console.log('Open http://localhost:3000'));
   ```
4. Open http://localhost:3000 in your browser and look at the terminal. After a few seconds the terminal shows `Active: High (success)`, or Medium or Low. `status` is `success` when the sealed result redeemed, and for any other status the value is Medium. The terminal shows `Passive` and the value when the browser tests didn't run.

`fod.complete` fires a little later than it would without Human Confidence, because the script runs the browser tests and sends their answers back first. @ref HumanConfidence_Overview explains when the properties arrive, and what your page's Content Security Policy must allow.

---

## Find out more

- @ref HumanConfidence_Overview
- @ref Services_Cloud_ResourceKeys
- @ref PipelineApi_Features_ClientSideEvidence, for how the 51Degrees script works in the browser
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Derived%7CHuman%20Detection)

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
