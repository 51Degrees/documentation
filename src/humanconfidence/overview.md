@page HumanConfidence_Overview Human Confidence overview

# Introduction

Human Confidence tells you how likely it is that a person is looking at the page. The value for each visit is High, Medium, or Low.

It comes from the 51Degrees cloud as two properties of the `derived` element, on the Pro plan, our cloud service, and on the Bespoke plan for your own servers. `HumanConfidence` holds the value. `HumanConfidenceSource` says how it was reached, and is Passive or Active. Where Human Confidence can't be worked out for a request, `HumanConfidence` has no value, and reading it gives a message that says what happened and what to do.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

To try it, follow the [Quick Start](@ref HumanConfidence_Quickstart).

---

## The values

| Value | Meaning | What websites usually do |
| ----- | ------- | ------------------------ |
| High | High confidence that a person is reading the page. | Let the request through. |
| Medium | Mixed signals. Could be a person, could be a script. | Serve the page, or challenge with a CAPTCHA or a sign-in first. |
| Low | Almost certainly no person is reading it. | Refuse the request, or serve a version of the page made for machines. |

`HumanConfidenceSource` is Passive when the value was reached without the 51Degrees browser tests, and Active when the visitor's browser ran them. Act on `HumanConfidence` whichever source it has.

---

## Sealed results and redeeming

A browser can send your server anything, so the cloud never gives a browser the value. When the 51Degrees client script asks for Human Confidence, `HumanConfidence` reaches the page as a sealed result, a long value the browser carries but can't read or change. It is sealed whether `HumanConfidenceSource` is Passive or Active.

Your page code hands the sealed result to your server every time, without looking at `HumanConfidenceSource`. Your server then redeems it with a License Key valid for Human Confidence, from the account whose Resource Key the page used, and gets the value back. A sealed result redeems once, within 10 seconds of the cloud making it, and only for the page it was made for. That page is identified by a transaction, a value made on your server for each page. The Cloud Request Engine in your 51Degrees package makes and checks it for you.

Your server can redeem in three ways.

- **Through its Pipeline.** This is the normal route. The page's sealed result goes into the Pipeline as evidence, the Cloud Request Engine redeems it in its usual call to the cloud, and your code reads `HumanConfidence` and `HumanConfidenceSource`. When a sealed result doesn't redeem, `HumanConfidence` is Medium and `HumanConfidenceSource` has no value, and the message on `HumanConfidenceSource` says why and what to do. There is no status to read.
- **With the Human Confidence class library** in your language's package, outside a Pipeline.
- **With your own request** to the cloud's `hc/redeem` endpoint.

The class library and `hc/redeem` also give a status, being `success`, `expired`, `replayed`, `unreadable`, or `unconfirmed`. Wherever the status isn't `success`, `HumanConfidence` is Medium and there is no `HumanConfidenceSource`.

@ref Services_Cloud_HumanConfidence shows each route, with the classes and methods for each language.

A server that calls the cloud with a License Key valid for Human Confidence, asks for `HumanConfidence`, and passes on the visitor's evidence gets the value in the clear, with nothing to redeem. The cloud never sees the visitor's own connection on such a call, so the server sends the visitor's IP address as `client-ip` and, where it has them, the visitor's TLS and HTTP/2 fingerprints as `ja4` and `h2`.

---

## When the properties arrive

Asking for `HumanConfidence` adds the browser tests to the 51Degrees client script, as the property `browserderived.BrowserTestsJavaScript`. That changes when the client script reports complete.

- **The first response.** The `fod` object holds every property from the first response straight away. `HumanConfidenceSource` is Passive, and `HumanConfidence` is a sealed result.
- **The next response.** The client script runs the browser tests and sends their answers with its next request. The response to that request has `HumanConfidenceSource` Active where the tests ran, or Passive where they couldn't, and `HumanConfidence` is a sealed result either way.
- **Completion.** The client script reports complete, calling `fod.complete` and resolving `fod.promise`, only after that second response. Code in `fod.complete` therefore runs later than it would without Human Confidence, by the time the tests take and one more request. The tests always finish, whether they pass, fail, or run out of time, so a page is never left waiting.

If you need properties that don't depend on Human Confidence sooner, read them in the client script's change handlers or from the `fod` object rather than waiting for `fod.complete`.

---

## What your page's Content Security Policy must allow

The browser tests run in the visitor's browser. If your page sets a Content Security Policy, the policy must allow these.

| Directive | Must allow |
| --------- | ---------- |
| `script-src` | The 51Degrees cloud host, for example `https://cloud.51degrees.com`, and `'unsafe-eval'` |
| `connect-src` | The same cloud host, so the client script can send the answers back |
| `worker-src` | `blob:` |

A page whose policy blocks any of these runs no browser tests. It still gets every property, with `HumanConfidenceSource` Passive and `HumanConfidence` a sealed result for your server to redeem.

---

## Human Confidence in a 51Did

A 51Did can carry a Human Confidence Value of its own, being High, Medium, or Low as the browser tests worked it out on the call that made the 51Did, or Absent where no value was worked out. It is separate from the two properties above, and needs no redeem. The cloud returns it only to a call that presents a License Key valid for Human Confidence. A request that asks for a 51Did and for `HumanConfidence` gets its 51Did on the response that carries the browser test answers. See @ref Identifiers_51Did for the details.

---

## Two ways to use it

**Measure.** Send Human Confidence to your analytics as a custom dimension and your reports show how much of your traffic is likely to be people. Nothing changes for your visitors. Because the page holds only a sealed result, your server redeems it and sends the value to your analytics. The steps for any analytics tool are in @ref HumanConfidence_Analytics, and there's a separate page for Google Analytics 4, @ref Integrations_GoogleAnalytics.

**Act.** Before your server sends a page, it redeems the sealed result from the visitor's browser and decides what to send. See @ref Services_Cloud_HumanConfidence for the code.

You can do either on its own, or measure first and act once you know your numbers.

---

## Crawlers that say what they are

Search engines and other crawlers that name themselves don't need Human Confidence. The crawler properties identify them by name and by what they use your content for, and those properties are on every plan, including the free one.

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
