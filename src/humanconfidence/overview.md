@page HumanConfidence_Overview Human Confidence overview

# Introduction

Human Confidence tells you how likely it is that a person is looking at the page. The value for each visit is High, Medium, or Low, or Unknown where there is insufficient evidence to give a rating.

It comes from the 51Degrees cloud as the property `derived.HumanConfidence`, on the Pro plan, our cloud service, and on the Bespoke plan for your own servers. A second property, `derived.HumanConfidenceSource`, says how the value was worked out.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

To try it, follow the [Quick Start](@ref HumanConfidence_Quickstart).

---

## The values

| Value | Meaning | What websites usually do |
| ----- | ------- | ------------------------ |
| High | High confidence that a person is reading the page. | Let the request through. |
| Medium | Mixed signals. Could be a person, could be a script. | Serve the page, or challenge with a CAPTCHA or a sign-in first. |
| Low | Almost certainly no person is reading it. | Refuse the request, or serve a version of the page made for machines. |
| Unknown | There is insufficient evidence to give a rating. | Treat it as Medium. |

---

## Passive and Active

`HumanConfidenceSource` says how the value was worked out.

| Source | How the value was worked out | What `HumanConfidence` holds |
| ------ | ---------------------------- | ---------------------------- |
| Passive | From the request alone, before any browser tests ran. | The value. |
| Active | The browser also ran the 51Degrees browser tests, and the cloud judged their answers. | A sealed result. The browser carries the sealed result but can't read or change it. |

Read `HumanConfidenceSource` before you read `HumanConfidence`. Where `HumanConfidence` has no value, `HumanConfidenceSource` has no value either, and the response gives the same reason for both.

**Redeeming.** Your server sends the sealed result back to the cloud with a License Key on the page's Resource Key, and the cloud answers with the value. A sealed result redeems once, within 10 seconds. When the sealed result doesn't redeem, the value is Medium. @ref Services_Cloud_HumanConfidence shows how.

Never act on a value the browser sends to your server, because a browser can send anything. Act on a value your server got from the cloud.

Passive, Active, the sealed result and redeeming apply to the 51Degrees cloud service, and a self-hosted container on the Bespoke plan returns the value itself.

---

## When the properties arrive

Asking for `HumanConfidence` adds the browser tests to the 51Degrees client script, as the property `browserderived.BrowserTestsJavaScript`. That changes when the client script reports complete.

- **On a page.** The `fod` object holds the properties from the first response straight away, with a Passive `HumanConfidence`. The client script then runs the browser tests and sends their answers with its next request, and the response to that request carries the Active sealed result. The client script reports complete, calling `fod.complete` and resolving `fod.promise`, after its last round. So code in `fod.complete` runs later than it would without Human Confidence, by the time the tests take and one more request. The tests stop after at most 30 seconds.
- **Where the tests can't run.** `HumanConfidence` stays Passive.
- **On a server, with no page.** A server that asks the cloud for `HumanConfidence` with no page gets a Passive value straight away. That value is about the server's own call, not a visitor. To act on a visitor, redeem the sealed result from the visitor's page.
- **A 51Did.** A request that asks for a 51Did as well as `HumanConfidence`, and is handed the browser tests, gets no 51Did until the browser test answers come back. See *When the request also asks for Human Confidence* on @ref Identifiers_51Did.

If you need only properties that don't depend on Human Confidence, read them from the `fod` object rather than waiting for `fod.complete`.

---

## What your page's Content Security Policy must allow

The browser tests run in the visitor's browser. If your page sets a Content Security Policy, the policy must allow:

- `script-src` with the 51Degrees cloud host, for example `https://cloud.51degrees.com`, and `'unsafe-eval'`
- `connect-src` with the same cloud host, so the client script can send the answers back
- `worker-src blob:`

A page whose policy blocks any of these can't run the tests, so `HumanConfidence` on that page stays Passive and is never Active.

---

## Two ways to use it

**Measure.** Send Human Confidence to your analytics as a custom dimension and your reports show how much of your traffic is likely to be people. Nothing changes for your visitors. The page sends a Passive value itself. For a visit that ran the browser tests, the page hands the sealed result to your server, and your server redeems the sealed result and sends the value to your analytics. The steps for any analytics tool are in @ref HumanConfidence_Analytics, and there's a separate page for Google Analytics 4, @ref Integrations_GoogleAnalytics.

**Act.** Before your server sends a page, it redeems the sealed result from the visitor's browser and decides what to send. See @ref Services_Cloud_HumanConfidence for the code.

You can do either on its own, or measure first and act once you know your numbers.

---

## Crawlers that say what they are

Search engines and other crawlers that name themselves don't need Human Confidence. The crawler properties identify them by name and by what they use your content for, and those properties are on every plan, including the free one.

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
