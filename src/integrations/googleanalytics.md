@page Integrations_GoogleAnalytics Google Analytics 4 (GA4)

Send 51Degrees properties to Google Analytics 4 as custom dimensions, and you can break down any GA4 report by them. You can see the device, what it cost when it came out and how old it is, the browser and operating system, the country and region of the visitor's IP address, whether the visit is a crawler, and Human Confidence, which says how confident 51Degrees is that a person is viewing the page.

Google Analytics 4 already filters some bot traffic. Google says GA4 automatically excludes "traffic from known bots and spiders", identified "using a combination of Google research and the International Spiders and Bots List, maintained by the Interactive Advertising Bureau" ([Google Analytics Help, known bot-traffic exclusion](https://support.google.com/analytics/answer/9888366), and the [IAB/ABC International Spiders and Bots List](https://www.iab.com/guidelines/iab-abc-international-spiders-bots-list/)). You can't turn that off, and GA4 won't tell you how much it excluded. Everything else is counted as users, including AI agents driving a real browser, because they load the page and fire the tag just as a person's browser would. The crawler properties and Human Confidence let you look at that traffic yourself.

For other analytics tools, see @ref HumanConfidence_Analytics.

# The properties

Pick the ones you want. Each is sent as an event parameter named after the element and the property, in lower case. The plan is the lowest one that includes the property, and every higher plan includes it too. [Compare plans](https://51degrees.com/pricing).

| Parameter | Property | What it holds | Plan |
| --- | --- | --- | --- |
| `device_devicetype` | DeviceType | The type of device, such as Desktop, SmartPhone or Tablet | Free |
| `device_iscrawler` | IsCrawler | True when the traffic identifies itself as a crawler | Free |
| `device_crawlername` | CrawlerName | The crawler's name, or NotCrawler | Free |
| `device_crawlerusage` | CrawlerUsage | What the crawler reads content for, such as search, AI indexing, AI model training or archiving, sent as one comma-separated value | Free |
| `device_hardwarevendor` | HardwareVendor | The company that makes the device or mainly sells it, such as Samsung | Essentials |
| `device_hardwarename` | HardwareName | The device's marketing names, such as Xperia Z5 | Essentials |
| `device_releaseage` | ReleaseAge | The age of the device in months since it was released | Essentials |
| `device_browsername` | BrowserName | The name of the browser | Essentials |
| `device_platformname` | PlatformName | The name of the operating system | Essentials |
| `device_isartificialintelligence` | IsArtificialIntelligence | True when the crawler works for an AI purpose, going by its CrawlerUsage | Essentials |
| `device_priceband` | PriceBand | The device's recommended retail price when it was released, as a range in US dollars | Pro |
| `derived_humanconfidence` | HumanConfidence | How confident 51Degrees is that a person is viewing the page, High, Medium, or Low. Your server sends it | Pro |
| `derived_humanconfidencesource` | HumanConfidenceSource | Passive when the value was reached without the 51Degrees browser tests, Active when the browser ran them. Your server sends it | Pro |
| `ip_countrycode` | CountryCode | The 2-character ISO 3166-1 code of the country the IP address is in | Pro |
| `ip_state` | State | The top-level subdivision, such as a US state or a UK country | Pro |
| `ip_region` | Region | The subdivision one level below State | Pro |

The last three come from @ref IpIntelligence_Overview, which looks up the visitor's IP address, so the visitor is never asked to share their location.

# Step 1. Create a Resource Key

[Create a Resource Key from this link](https://configure.51degrees.com/AQRVdgJ-Hdo_5wU130g). It opens with Human Confidence, the properties Human Confidence needs, and the crawler properties already ticked. Check that HumanConfidenceSource is ticked too, and tick it if it isn't. Tick the other properties you want from the table, untick Human Confidence and HumanConfidenceSource if your plan doesn't include them, and add the License Key from your plan.

Select only the properties you will send. HardwareName, PriceBand, and ReleaseAge depend on the detected model. For some devices, including iPhones, the client script gathers additional evidence before sending the event.

The key sits in your page where anyone can read it, so limit it to your own domains, otherwise someone else could spend your requests. If you send Human Confidence, your server's Cloud Request Engine calls the cloud with the same key, so give it one of those domains as its request origin, for example `cloudRequestOrigin` in Node.js.

# Step 2. Send one event to GA4

The page holds Human Confidence only as a sealed result, which the browser can't read, so GA4 can only get the value from your server. The event goes one of two ways.

- When `humanconfidence` has a value, the page hands it, its page id, and the other values to your server, whatever `HumanConfidenceSource` says. The Cloud Request Engine in your server's 51Degrees Pipeline redeems the sealed result, and your server sends the event with the [GA4 Measurement Protocol](https://developers.google.com/analytics/devguides/collection/protocol/ga4/sending-events).
- When `humanconfidence` has no value, for example because your key doesn't have Human Confidence, the page sends the event with `gtag`, without either Human Confidence parameter.

For Human Confidence, your server sets up a Cloud Request Engine with your Resource Key and the License Key, as @ref Services_Cloud_HumanConfidence shows. For each page it serves, it asks the engine for a new Human Confidence page, and writes the script's address in place of `SCRIPT_ADDRESS` and the page id in place of `PAGE_ID`. The address carries the page's transaction. If you don't send Human Confidence, load the script from `https://cloud.51degrees.com/api/v4/RESOURCE_KEY.js` instead.

Add the 51Degrees script below your Google tag (gtag.js), with your GA4 measurement ID in place of `G-XXXXXXXXXX`. When the script finishes, `fod.complete` passes the values to your function, and the event is called `fod` whichever way it goes. A property that isn't on your key is left out of the event.

```html
<script src="SCRIPT_ADDRESS"></script>
<script>
  // Ask gtag.js for the IDs your server needs while the page loads, so a
  // sealed result can go to your server the moment it arrives.
  var ga4 = {};
  gtag('get', 'G-XXXXXXXXXX', 'client_id', function (id) { ga4.clientId = id; });
  gtag('get', 'G-XXXXXXXXXX', 'session_id', function (id) { ga4.sessionId = id; });
  var PAGE = 'PAGE_ID';
  var fodSent = false;
  fod.complete(function (data) {
    // Send once, even if the values are refreshed later.
    if (fodSent) return;
    fodSent = true;
    var params = {};
    // Adds a value when the key includes the property. A list, such as
    // HardwareName or CrawlerUsage, becomes one comma-separated value.
    function add(element, property) {
      var values = data[element];
      if (values && values[property] !== undefined && values[property] !== null) {
        params[element + '_' + property] = String(values[property]);
      }
    }
    ['devicetype', 'iscrawler', 'crawlername', 'crawlerusage',
     'hardwarevendor', 'hardwarename', 'releaseage', 'browsername',
     'platformname', 'isartificialintelligence', 'priceband']
      .forEach(function (property) { add('device', property); });
    ['countrycode', 'state', 'region']
      .forEach(function (property) { add('ip', property); });
    var sealed = (data.derived || {}).humanconfidence;
    if (sealed) {
      // A sealed result. Your server redeems it and sends the event.
      fetch('/fod-event', {
        method: 'POST',
        keepalive: true,
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          humanconfidence: sealed,
          humanconfidencepage: PAGE,
          clientId: ga4.clientId,
          sessionId: ga4.sessionId,
          pageLocation: location.href,
          params: params
        })
      });
      return;
    }
    gtag('event', 'fod', params);
  });
</script>
```

On your server, add a route that takes what the page posts. The example uses Express, Node.js 18 or later, and the `pipeline` from @ref Services_Cloud_HumanConfidence, whose Cloud Request Engine holds the License Key. It needs two more settings that stay on the server, being your measurement ID and a Measurement Protocol API secret. To create the API secret in GA4, go to Admin, then Data collection and modification, then Data streams, choose your web stream, then Measurement Protocol API secrets, and Create.

```js
// GA4_MEASUREMENT_ID and GA4_API_SECRET stay on the server.
const GA4 = 'https://www.google-analytics.com/mp/collect';
const TIMEOUT_MS = 2000; // 2 second limit for the call to GA4
// The parameters this guide names, the only ones taken from the page. The
// server sets the two Human Confidence parameters itself.
const NAMES = new Set([
  'device_devicetype', 'device_iscrawler', 'device_crawlername',
  'device_crawlerusage', 'device_hardwarevendor', 'device_hardwarename',
  'device_releaseage', 'device_browsername', 'device_platformname',
  'device_isartificialintelligence', 'device_priceband',
  'ip_countrycode', 'ip_state', 'ip_region'
]);

app.post('/fod-event', express.json(), async (req, res) => {
  res.sendStatus(204);
  const {
    humanconfidence, humanconfidencepage, clientId, sessionId,
    pageLocation, params = {}
  } = req.body ?? {};
  if (typeof humanconfidence !== 'string') return;
  // Redeem once, as soon as the page posts.
  const flowData = pipeline.createFlowData();
  flowData.evidence.add('query.humanconfidence', humanconfidence);
  flowData.evidence.add('query.humanconfidencepage',
    String(humanconfidencepage ?? ''));
  await flowData.process();
  if (typeof clientId !== 'string') {
    console.log('No GA4 client ID, so no event');
    return;
  }
  const event = { session_id: sessionId, engagement_time_msec: 100 };
  if (typeof pageLocation === 'string') {
    event.page_location = pageLocation.slice(0, 1000);
  }
  for (const [name, value] of Object.entries(params)) {
    if (NAMES.has(name)) event[name] = String(value).slice(0, 100);
  }
  const { humanconfidence: value, humanconfidencesource: source } =
    flowData.derived;
  if (value.hasValue) event.derived_humanconfidence = value.value;
  if (source.hasValue) {
    event.derived_humanconfidencesource = source.value;
  } else {
    // Medium, because the sealed result didn't redeem. This says why.
    console.log('51Degrees:', source.noValueMessage);
  }
  try {
    await fetch(GA4 + '?' + new URLSearchParams({
      measurement_id: process.env.GA4_MEASUREMENT_ID,
      api_secret: process.env.GA4_API_SECRET
    }), {
      method: 'POST',
      body: JSON.stringify({
        client_id: clientId,
        events: [{ name: 'fod', params: event }]
      }),
      signal: AbortSignal.timeout(TIMEOUT_MS)
    });
  } catch (error) {
    console.error('GA4:', error.message);
  }
});
```

- The page asks gtag.js for the client ID and session ID when it loads, and sends them with the sealed result, so GA4 counts the server's event in the same visit as the page's. It sends the page's address too, which the server passes on as `page_location` so your reports can break the event down by page.
- The server takes only the parameters in the table from the page, and sets `derived_humanconfidence` and `derived_humanconfidencesource` itself from what its Pipeline gives. When the sealed result didn't redeem, the value is Medium, there is no `derived_humanconfidencesource`, and the server logs the message that says why.
- Each sealed result redeems once. If your server also gates pages with Human Confidence, send the value it already has for the visit rather than redeeming again.
- GA4 takes event parameter values of 100 characters or fewer on a standard property, and `page_location` values of 1,000 characters or fewer, so the server cuts each one to that length.

The event doesn't include a page view.

While testing, add `debug_mode: true` to the event parameters and watch for `fod` in DebugView (Admin, then Data display). For the server's events you can also post to `https://www.google-analytics.com/debug/mp/collect` instead, which checks the event and answers with any problems it finds, and doesn't record it. Take both out before you go live.

# Step 3. Register the custom dimensions

In GA4, go to Admin, then Data display, then Custom definitions. Create a custom dimension for each parameter you send, with Event scope and the parameter name exactly as it is in the table, for example `device_priceband`.

A standard GA4 property allows 50 event-scoped custom dimensions. Expect the values in reports 24 to 48 hours after the first events.

# Step 4. Build the reports

Add any of the custom dimensions as a secondary dimension on a report, or build an exploration around them. Some places to start:

- Conversion rate by price band or by device age, to see whether people on newer or more expensive devices behave differently.
- Engagement by country and region, from the visitor's IP address.
- Crawlers by name and usage, page by page, to see which ones read what.
- A conversion rate filtered to Human Confidence High covers the visits most likely to be people. Every Human Confidence value comes from your server, and `derived_humanconfidencesource` says whether it was reached with the browser tests. Break Medium and Low down by page to see which pages they visit and how that changes month to month. There are more ideas in @ref HumanConfidence_Analytics.

# WordPress

You don't need the code on WordPress. The free [51Degrees WordPress plugin](https://wordpress.org/plugins/51degrees-optimize-by-device-location/) connects to GA4 from its Google Analytics tab and tracks the properties on your Resource Key as custom dimensions. For that connection the key has to be limited to your domains. The steps are in @ref DeviceDetection_OtherIntegrations_Wordpress.

# Find out more

- [The property dictionary](https://51degrees.com/developers/property-dictionary), for every property and the plan it needs
- @ref HumanConfidence_Analytics, for any analytics tool
- @ref IpIntelligence_Overview, for the country, state and region of an IP address
- @ref Services_Cloud_HumanConfidence, to act on Human Confidence on your server

[Compare plans](https://51degrees.com/pricing). The Pro plan, which includes Human Confidence, can be [bought online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp). Ask us about the Bespoke plan, which adds every property and on-premise use, through the [contact page](https://51degrees.com/contact-us).
