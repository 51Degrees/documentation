@page HumanConfidence_Analytics Human and bot traffic in your analytics

Analytics tools count a visit once the tag fires. Most leave out crawlers that announce themselves and count everything else. An AI agent driving a real browser loads the page and runs the JavaScript like anyone else, so it's counted as a user, and a rise in visits may have nothing to do with people.

You can split that out yourself by sending Human Confidence and the crawler properties to your analytics as custom dimensions. Then you can filter any report by them. We record it this way for every visit to 51degrees.com.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

# What to send

| Property | What it tells you | Example values | Custom dimension name |
| -------- | ----------------- | -------------- | --------------------- |
| HumanConfidence | How likely it is that a person is looking at the page. | High, Medium, Low | `derived_humanconfidence` |
| HumanConfidenceSource | Whether the value was reached without the 51Degrees browser tests, or after the browser ran them. | Passive, Active | `derived_humanconfidencesource` |
| IsCrawler | Whether the request says it's an automated process. | true, false | `device_iscrawler` |
| CrawlerName | Which crawler. | OpenAI GPTBot, NotCrawler | `device_crawlername` |
| CrawlerUsage | What the crawler uses your content for. | Train, Input, Index, Search, N/A | `device_crawlerusage` |
| IsArtificialIntelligence | Whether the crawler works for an AI purpose. | True, False, N/A | `device_isartificialintelligence` |

Each name is the engine, then the property, in lower case. The [51Degrees WordPress plugin](https://wordpress.org/plugins/51degrees-optimize-by-device-location/) uses the same names, so a WordPress site and a hand-coded one can share one set of dimensions.

What your tool calls a custom dimension varies. Matomo calls it a custom dimension, Adobe Analytics uses an eVar or a prop, and Google Analytics 4 takes an event parameter that you register as a custom dimension.

# Get the values into your analytics

The page can send the crawler properties itself. Human Confidence is different, because the page holds it only as a sealed result that the browser can't read. The page hands the sealed result to your server, whatever `HumanConfidenceSource` says, and the Cloud Request Engine in your server's 51Degrees Pipeline redeems it. Your server then sends `HumanConfidence` and `HumanConfidenceSource` to your analytics tool through its server-side API, such as the GA4 Measurement Protocol or Matomo's Tracking HTTP API.

1. [Create a Resource Key from this link](https://configure.51degrees.com/AQRVdgJ-Hdo_5wU130g). It opens with the properties in the table, and the ones Human Confidence needs, already ticked. Check that HumanConfidenceSource is ticked too, and tick it if it isn't. Add the License Key from your plan.
2. The key sits in your page where anyone can read it, so limit it to your own domains. Otherwise someone else could use it and spend your requests. Your server's Cloud Request Engine calls the cloud with the same key, so give it one of those domains as its request origin, for example `cloudRequestOrigin` in Node.js.
3. Set up the Cloud Request Engine on your server with your Resource Key and the License Key, as @ref Services_Cloud_HumanConfidence shows. For each page you serve, ask it for a new Human Confidence page. It gives a page id, and the address to load the 51Degrees script from, which carries the page's transaction.
4. Add the 51Degrees script after your analytics tag, from that address, with the page id in place of `PAGE_ID`, and pick up the values when it finishes.

```html
<script src="SCRIPT_ADDRESS"></script>
<script>
  var PAGE = 'PAGE_ID';
  var fodSent = false;
  fod.complete(function (data) {
    // Send once, even if the values are refreshed later.
    if (fodSent) return;
    fodSent = true;
    var device = data.device || {};
    var values = {
      device_iscrawler: String(device.iscrawler),
      device_crawlername: device.crawlername,
      // A list for most crawlers, sent as one comma-separated value.
      device_crawlerusage: String(device.crawlerusage),
      device_isartificialintelligence: String(device.isartificialintelligence)
    };
    // Pass values to your analytics tool here.

    // Always hand the sealed result and the page id to your server, which
    // redeems it and sends both Human Confidence properties.
    var form = new URLSearchParams();
    form.set('humanconfidence', (data.derived || {}).humanconfidence || '');
    form.set('humanconfidencepage', PAGE);
    // Add what your tool uses to tie the server's event to this visit.
    fetch('/human-confidence', { method: 'POST', body: form, keepalive: true });
  });
</script>
```

5. Where the first comment says, hand `values` to whatever call your tool uses for custom dimensions or event properties. For GA4 that's one `gtag` event, and @ref Integrations_GoogleAnalytics walks through it.
6. On your server, add the route the page posts to. It processes the sealed result through the Pipeline and sends the two properties to your analytics. Your tool needs to know which visit the values belong to, so add whatever your tool uses for that where the page's last comment says. For GA4 that's the client ID and the session ID, as @ref Integrations_GoogleAnalytics shows. This route uses Express and the `pipeline` from @ref Services_Cloud_HumanConfidence.

```js
app.post('/human-confidence', express.urlencoded({ extended: false }),
  async (req, res) => {
    res.sendStatus(204);
    const sealed = String(req.body.humanconfidence ?? '');
    if (sealed.trim() === '') return;
    const flowData = pipeline.createFlowData();
    flowData.evidence.add('query.humanconfidence', sealed);
    flowData.evidence.add('query.humanconfidencepage',
      String(req.body.humanconfidencepage ?? ''));
    await flowData.process();
    const { humanconfidence, humanconfidencesource } = flowData.derived;
    const values = {};
    if (humanconfidence.hasValue) {
      values.derived_humanconfidence = humanconfidence.value;
    }
    if (humanconfidencesource.hasValue) {
      values.derived_humanconfidencesource = humanconfidencesource.value;
    } else {
      // Medium, because the sealed result didn't redeem. This says why.
      console.log('51Degrees:', humanconfidencesource.noValueMessage);
    }
    // Pass values to your analytics tool's server-side API here, for the
    // visit the page named.
  });
```

When a sealed result doesn't redeem, the server sends Medium and no `derived_humanconfidencesource`. Each sealed result redeems once, so if your server also gates pages with Human Confidence, send the value it already has for the visit rather than redeeming again.

# What to look at

Put Human Confidence next to the reports you already read. Every Human Confidence value comes from your server, and `derived_humanconfidencesource` says whether it was reached with the browser tests.

- Filter conversions to High to get a conversion rate for the visits most likely to be people, and compare it with your overall rate.
- Chart Medium and Low by month and by page, alongside High.
- Use CrawlerName, CrawlerUsage, and IsArtificialIntelligence to see which crawlers read which pages, and whether they index, train, or answer questions with them. Then set your robots.txt rules from what you see.

![Monthly visits by Human Confidence on a demonstration site, May to September, with known crawlers removed](images/human-confidence-analytics.svg)

This chart comes from a demonstration site, with known crawlers removed. From July, Low and Medium grew and High fell.

# Crawlers that never run the page

Plenty of crawlers don't run JavaScript. They never reach your tag, so your analytics never counts them. IsCrawler picks up the ones that do run it. You can keep them in, to see which AI crawlers read your pages, or send the values only when `device.iscrawler` is false. Either way, an agent that hides what it is still gets counted. Filter on Human Confidence to separate the visits most likely to be people from the rest.

# Find out more

- @ref Integrations_GoogleAnalytics, to send Human Confidence and the other 51Degrees properties to your GA4 reports
- @ref Services_Cloud_HumanConfidence, to act on the value on your server, with the classes for each language
- @ref HumanConfidence_Overview, for what the values mean and when they arrive
- @ref PipelineApi_Features_ClientSideEvidence, for how the 51Degrees script works in the browser
- [Human Confidence in the property dictionary](https://51degrees.com/developers/property-dictionary?item=Derived%7CHuman%20Detection)

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
