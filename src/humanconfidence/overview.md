@page HumanConfidence_Overview Human Confidence overview

# Introduction

Human Confidence tells you how likely it is that a person is looking at the page. The value for each visit is High, Medium, or Low. Where it can't be worked out, it has no value, and the response says why.

A browser is only ever given the value sealed, and can't read it. Your server gets the value by redeeming the sealed value that the page passes to it, and it needs a License Key valid for Human Confidence to do that. If your server's edge can measure the visitor's JA4, HTTP/2 settings, and IP address, your server can call the cloud with those directly instead.

It comes from the 51Degrees cloud as the property `derived.HumanConfidence`, on the Pro plan, our cloud service, and on the Bespoke plan for your own servers.

**Get a License Key with Human Confidence:** [buy the Pro plan online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp) for the cloud service, or [talk to us](https://51degrees.com/contact-us) about the Bespoke plan to run it on your own servers in a Docker container. [Compare plans](https://51degrees.com/pricing).

To try it, follow the [Quick Start](@ref HumanConfidence_Quickstart).

---

## The values

| Value | Meaning | What websites usually do |
| ----- | ------- | ------------------------ |
| High | High confidence that a person is reading the page. | Let the request through. |
| Medium | Mixed signals. Could be a person, could be a script. | Serve the page, or challenge with a CAPTCHA or a sign-in first. |
| Low | Almost certainly no person is reading it. | Refuse the request, or serve a version of the page made for machines. |
| No value | It couldn't be worked out. The response says why. | Treat it as Medium. |

---

## Two ways to use it

**Measure.** Send Human Confidence to your analytics as a custom dimension and your reports show how much of your traffic is likely to be people. Nothing changes for your visitors. The steps for any analytics tool are in @ref HumanConfidence_Analytics, and there's a separate page for Google Analytics 4, @ref Integrations_GoogleAnalytics.

**Act.** Your page hands the sealed value to your server, which redeems it and decides what to send. See @ref Services_Cloud_HumanConfidence for the code.

You can do either on its own, or measure first and act once you know your numbers.

---

## Crawlers and signed requests

Search engines and other crawlers that name themselves don't need Human Confidence. The crawler properties identify them by name and by what they use your content for, and those properties are on every plan, including the free one.

A request whose User-Agent names a crawler always gets Low. So does a request that carries a Web Bot Auth signature, wherever its signature headers reach Human Confidence. `IsCrawler` is `True` for both, and Human Confidence reads it. See @ref PipelineApi_Features_AgentSignature for which requests count as signed.

Human Confidence needs the Pro plan, which you can [buy online](https://51degrees.com/referrer?url=https%3A%2F%2F51degrees-eu.chargifypay.com%2Fsubscribe%2Fsby5q4mtwdrd%2Fpro-monthly&conversion=SignUp), or the Bespoke plan for your own servers. Ask us about Bespoke through the [contact page](https://51degrees.com/contact-us).
