@page HumanConfidence_Analytics Human and bot traffic in your analytics

Analytics tools count a visit once the tag fires. Most leave out crawlers that announce themselves and count everything else. An AI agent driving a real browser loads the page and runs the JavaScript like anyone else, so it's counted as a user, and a rise in visits may have nothing to do with people.

You can split that out yourself by sending Human Confidence and the crawler properties to your analytics as custom dimensions. Then you can filter any report by them. We record it this way for every visit to 51degrees.com.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

# What to send

| Property | What it tells you | Example values | Custom dimension name |
| -------- | ----------------- | -------------- | --------------------- |
| HumanConfidence | How likely it is that a person is looking at the page. The page sends a Passive value, and your server sends a redeemed one. | High, Medium, Low, Unknown | `derived_humanconfidence` |
| HumanConfidenceSource | How the value was worked out, from the request alone or after the browser ran the 51Degrees browser tests. | Passive, Active | `derived_humanconfidencesource` |
| IsCrawler | Whether the request says it's an automated process. | true, false | `device_iscrawler` |
| CrawlerName | Which crawler. | OpenAI GPTBot, NotCrawler | `device_crawlername` |
| CrawlerUsage | What the crawler uses your content for. | Train, Input, Index, Search, N/A | `device_crawlerusage` |
| IsArtificialIntelligence | Whether the crawler works for an AI purpose. | True, False, N/A | `device_isartificialintelligence` |

Each name is the engine, then the property, in lower case. The [51Degrees WordPress plugin](https://wordpress.org/plugins/51degrees-optimize-by-device-location/) uses the same names, so a WordPress site and a hand-coded one can share one set of dimensions.

What your tool calls a custom dimension varies. Matomo calls it a custom dimension, Adobe Analytics uses an eVar or a prop, and Google Analytics 4 takes an event parameter that you register as a custom dimension.

# Get the values into your analytics

When a visit runs the 51Degrees browser tests, `HumanConfidenceSource` is Active and `HumanConfidence` holds a sealed result rather than a value. The browser can't read a sealed result, so the page hands it to your server. Your server redeems it with the cloud, and sends the value with the other properties to your analytics tool. When `HumanConfidenceSource` is Passive, the page sends the value itself. When `HumanConfidenceSource` has no value, for example because your key doesn't have Human Confidence, the page sends neither property.

1. [Create a Resource Key from this link](https://configure.51degrees.com/AQRVdgJ-Hdo_5wU130g). It opens with the properties in the table, and the ones Human Confidence needs, already ticked. Check that HumanConfidenceSource is ticked too, and tick it if it isn't. Add the License Key from your plan.
2. The key sits in your page where anyone can read it, so limit it to your own domains. Otherwise someone else could use it and spend your requests.
3. Add the 51Degrees script after your analytics tag and pick up the values when it finishes.

```html
<script src="https://cloud.51degrees.com/api/v4/RESOURCE_KEY.js"></script>
<script>
  var fodSent = false;
  fod.complete(function (data) {
    // Send once, even if the values are refreshed later.
    if (fodSent) return;
    fodSent = true;
    var derived = data.derived || {};
    var values = {
      device_iscrawler: String(data.device.iscrawler),
      device_crawlername: data.device.crawlername,
      // A list for most crawlers, sent as one comma-separated value.
      device_crawlerusage: String(data.device.crawlerusage),
      device_isartificialintelligence: String(data.device.isartificialintelligence)
    };
    if (derived.humanconfidencesource === 'Active') {
      // humanconfidence is a sealed result. Your server redeems it, within
      // 10 seconds, and sends the values.
      fetch('/fod-event', {
        method: 'POST',
        keepalive: true,
        headers: { 'Content-Type': 'application/json' },
        // Add what your tool uses to tie the event to this visit and page.
        body: JSON.stringify({
          sealedResult: derived.humanconfidence,
          values: values
        })
      });
      return;
    }
    if (derived.humanconfidencesource === 'Passive') {
      // humanconfidence is the value, so the page sends it.
      values.derived_humanconfidencesource = 'Passive';
      values.derived_humanconfidence = derived.humanconfidence;
    }
    // Pass values to your analytics tool here.
  });
</script>
```

4. Where the comment says, hand `values` to whatever call your tool uses for custom dimensions or event properties. For GA4 that's one `gtag` event, and @ref Integrations_GoogleAnalytics walks through it.
5. On your server, redeem the sealed result and send the values through your tool's server-side API, such as the GA4 Measurement Protocol or Matomo's Tracking HTTP API. Your tool needs to know which visit and which page the values belong to, so add whatever your tool uses for those where the page's comment says. For GA4 that's the client ID, the session ID and the page's address, as @ref Integrations_GoogleAnalytics shows.

```js
// On your server (Express shown). LICENSE_KEY stays on the server.
// The properties this page names, the only ones taken from the page. The
// server sets the two Human Confidence properties itself.
const NAMES = ['device_iscrawler', 'device_crawlername',
  'device_crawlerusage', 'device_isartificialintelligence'];

app.post('/fod-event', express.json(), async (req, res) => {
  res.sendStatus(204);
  const { sealedResult, values: sent = {} } = req.body ?? {};
  if (typeof sealedResult !== 'string') return;
  const values = {};
  for (const name of NAMES) {
    if (sent[name] !== undefined) values[name] = String(sent[name]);
  }
  try {
    // Redeem once, as soon as the page posts.
    const response = await fetch(
      'https://cloud.51degrees.com/api/v4/hc/redeem', {
        method: 'POST',
        body: new URLSearchParams({
          sealedResult, license: process.env.LICENSE_KEY
        }),
        signal: AbortSignal.timeout(2000)
      });
    const answer = await response.json();
    if (answer.humanConfidence) {
      // High, Medium or Low when status is success, and Medium for every
      // other status.
      if (answer.status !== 'success') console.log('Not redeemed:', answer.status);
      values.derived_humanconfidence = answer.humanConfidence;
      values.derived_humanconfidencesource = 'Active';
    } else {
      // Refused. Log the HTTP status only, because a refusal repeats the
      // License Key, and send no Human Confidence.
      console.log('Redeem refused with HTTP', response.status);
    }
  } catch (error) {
    console.error('51Degrees:', error.message);
  }
  // Pass values to your analytics tool's server-side API here, for the
  // visit and page the page named.
});
```

Redeem each sealed result once. If your server also gates pages with Human Confidence, use the value it redeemed for the gate in your analytics too, because a second redeem of the same sealed result answers `replayed`, and Medium. @ref Services_Cloud_HumanConfidence explains every answer the redeem call can give, with the same call in PHP and Python.

# What to look at

Put Human Confidence next to the reports you already read. A filter on High covers Passive values sent from the page and redeemed values sent from your server alike, and `derived_humanconfidencesource` says which each one is.

- Filter conversions to High to get a conversion rate for the visits most likely to be people, and compare it with your overall rate.
- Chart Medium and Low by month and by page, alongside High.
- Use CrawlerName, CrawlerUsage, and IsArtificialIntelligence to see which crawlers read which pages, and whether they index, train, or answer questions with them. Then set your robots.txt rules from what you see.

![Monthly visits by Human Confidence on a demonstration site, May to September, with known crawlers removed](images/human-confidence-analytics.svg)

This chart comes from a demonstration site, with known crawlers removed. From July, Low and Medium grew and High fell.

# Crawlers that never run the page

Plenty of crawlers don't run JavaScript. They never reach your tag, so your analytics never counts them. IsCrawler picks up the ones that do run it. You can keep them in, to see which AI crawlers read your pages, or send the values only when `device.iscrawler` is false. Either way, an agent that hides what it is still gets counted. Filter on Human Confidence to separate the visits most likely to be people from the rest.

# Find out more

- @ref Integrations_GoogleAnalytics, to send Human Confidence and the other 51Degrees properties to your GA4 reports
- @ref Services_Cloud_HumanConfidence, to act on the value on your server
- @ref PipelineApi_Features_ClientSideEvidence, for how the 51Degrees script works in the browser
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Derived%7CHuman%20Detection)

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
