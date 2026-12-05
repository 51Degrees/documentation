@page HumanConfidence_Quickstart Human Confidence quick start

# Getting started with Human Confidence

Human Confidence comes from the 51Degrees cloud service. It isn't in the on-premise data files.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

## Choose your integration

### Analytics
**Best for:** Finding out how much of your traffic is people before you change anything

**Benefits:**
- **Nothing changes for visitors** - Your reports gain a dimension, and every visitor gets the same page
- **Any analytics tool** - GA4, Matomo, Adobe Analytics or anything else that takes custom dimensions

**Things to consider:**
- **One server route** - The page holds only a sealed result, so a small route on your server redeems it and sends the value to your analytics
- **JavaScript only** - Crawlers that don't run JavaScript don't fire your tag either

**Guide:** @ref HumanConfidence_Analytics, with @ref Integrations_GoogleAnalytics for GA4

---

### Server
**Best for:** Deciding what each visit gets, for example a product page, an article, a listing, a form, or an API

**Benefits:**
- **Server-side decision** - Your server redeems the sealed result with the cloud, so a browser can't change the value
- **51Degrees packages** - The Cloud Request Engine in each language's package redeems the sealed result in its normal call to the cloud, so your code only reads two properties

**Things to consider:**
- **Holding page** - A visitor you haven't checked yet waits a few seconds on a holding page while the script and the browser tests run
- **License Key on the server** - The Cloud Request Engine redeems with it, and it never goes in a page
- **Network dependency** - The server checks once and keeps the value in the session for 30 minutes. If the cloud can't be reached, the sealed result isn't redeemed, so the value is Medium

**Guide:** @ref Services_Cloud_HumanConfidence

---

## Quick start

This uses Node.js 18 or later. Each language's package works the same way, and @ref Services_Cloud_HumanConfidence names the classes and methods for each one.

1. [Create a Resource Key from this link](https://configure.51degrees.com/AQRVdgJ-fPDE5gU130g). It opens with the properties Human Confidence needs already ticked. Check that HumanConfidenceSource is ticked too, and tick it if it isn't. Add the License Key from your plan, leave the domain list empty while you try it on your own computer, and create the key.
2. Open `https://cloud.51degrees.com/api/v4/YOUR_RESOURCE_KEY.json` in a browser to check the key. The `derived` member should hold `humanconfidence`. If it's `null`, `humanconfidencenullreason` beside it says why, for example that the key doesn't carry the property.
3. Install the two packages in a new folder.
   ```bash
   npm install fiftyone.pipeline.core fiftyone.pipeline.cloudrequestengine
   ```
4. Save this as `quickstart.js` in the same folder. It serves one page, which runs the 51Degrees script and posts the sealed result and its page id back. On the server, the Cloud Request Engine redeems the sealed result, and the code prints the two properties.
   ```js
   const { createServer } = require('node:http');
   const { PipelineBuilder } = require('fiftyone.pipeline.core');
   const { CloudRequestEngine, DerivedCloudEngine } =
     require('fiftyone.pipeline.cloudrequestengine');

   // The License Key stays on the server. The engine redeems with it.
   const engine = new CloudRequestEngine({
     resourceKey: process.env.RESOURCE_KEY,
     licenseKey: process.env.LICENSE_KEY
   });
   const pipeline = new PipelineBuilder({
     addJavaScriptBuilder: false,
     suppressProcessExceptions: true
   })
     .add(engine)
     .add(new DerivedCloudEngine())
     .build();

   // Each page gets its own page id, and a script address that carries the
   // transaction the engine keeps for that page.
   function page () {
     const { page, script } = engine.newHumanConfidencePage();
     return `<!DOCTYPE html>
   <title>Human Confidence quick start</title>
   <p>Look at the terminal.</p>
   <script src="${script}"></script>
   <script>
     var sent = false;
     fod.complete(function (data) {
       if (sent) return;
       sent = true;
       // Always send the sealed result and the page id.
       var form = new URLSearchParams();
       form.set('humanconfidence', (data.derived || {}).humanconfidence || '');
       form.set('humanconfidencepage', ${JSON.stringify(page)});
       fetch('/humanconfidence', { method: 'POST', body: form });
     });
   </script>`;
   }

   createServer(async (req, res) => {
     if (req.method !== 'POST') {
       res.writeHead(200, {
         'Content-Type': 'text/html',
         'Cache-Control': 'no-store'
       });
       return res.end(page());
     }
     let body = '';
     for await (const chunk of req) body += chunk;
     res.writeHead(204).end();
     const form = new URLSearchParams(body);
     const sealed = form.get('humanconfidence') || '';
     if (sealed.trim() === '') {
       console.log('No sealed result was posted.');
       return;
     }
     const flowData = pipeline.createFlowData();
     flowData.evidence.add('query.humanconfidence', sealed);
     flowData.evidence.add('query.humanconfidencepage',
       form.get('humanconfidencepage') || '');
     await flowData.process();
     for (const name of ['humanconfidence', 'humanconfidencesource']) {
       const property = flowData.derived[name];
       console.log(name + ':',
         property.hasValue ? property.value : property.noValueMessage);
     }
   }).listen(3000, () => console.log('Open http://localhost:3000'));
   ```
5. Run it with your Resource Key and the License Key you added to it.
   ```bash
   RESOURCE_KEY=YOUR_RESOURCE_KEY LICENSE_KEY=YOUR_LICENSE_KEY node quickstart.js
   ```
6. Open http://localhost:3000 in your browser and look at the terminal. After a few seconds it prints `humanconfidence` as High, Medium, or Low. When the sealed result didn't redeem, `humanconfidence` is Medium and the line for `humanconfidencesource` is a message that says why and what to do. Reload the page to try again, because each sealed result redeems once.

`fod.complete` fires a little later than it would without Human Confidence, because the script runs the browser tests and sends their answers back first. @ref HumanConfidence_Overview explains when the properties arrive, and what your page's Content Security Policy must allow.

---

## Find out more

- @ref HumanConfidence_Overview
- @ref Services_Cloud_HumanConfidence
- @ref Services_Cloud_ResourceKeys
- @ref PipelineApi_Features_ClientSideEvidence, for how the 51Degrees script works in the browser
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Derived%7CHuman%20Detection)

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
