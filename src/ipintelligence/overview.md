@page IpIntelligence_Overview IP Intelligence overview

# Introduction

IP Intelligence returns geolocation, ISP, connection type, and network information for IP addresses. Use this data to adapt content delivery and assess requests.

An alternative to MaxMind, IP2Location, IPinfo, DB-IP and Digital Element.

[Quick Start Guide](@ref IpIntelligence_Quickstart) - Get running in minutes.

---

## How it works


51Degrees uses an algorithm to identify IP network ranges and locations. The engine returns:

- **Network data:** ISP, organization, connection type
- **Location data:** Country, region, and city
- **Ultra-low latency:** Sub-millisecond with in-process in-memory deployment
- **Performance-critical ready:** Ideal for real-time servers, edge/load balancers, and high-load scenarios
- **Deployment flexibility:** In-process by default, with optional out-of-process or separate server deployment

Features include [randomized coordinates](@ref IpIntelligence_Features_Randomization) and [weighted results](@ref IpIntelligence_Features_Weighting).

See [technical specification](https://github.com/51Degrees/specifications/blob/main/ip-intelligence-specification/README%2Emd) for details.

---

## Advanced features


### Coverage

Data sourced from aggregating real device usage and multiple authoritative databases to provide comprehensive global coverage.

### Coordinate randomization

Coordinates returned for an IP address are [randomized](@ref IpIntelligence_Features_Randomization) to within 1km of the original point, which keeps them precise enough for practical applications.

### Weighted results

Use [weighted results](@ref IpIntelligence_Features_Weighting) to interpret location precision.

### Device Detection integration

Combine IP Intelligence with [Device Detection](@ref DeviceDetection_Overview) to use network, location, and device data together.

---

## Integration options


Choose what fits your stack:

- **On-premise:** Run detection on your own servers.
- **Cloud API:** No infrastructure headaches and always updated, with a free plan and monthly or yearly paid plans.

[Compare integration options](@ref IpIntelligence_Quickstart)

---

## Examples and getting started


Choose a quick start or an example for your application:

- [Quick Start Guide](@ref IpIntelligence_Quickstart)
- [Console Examples](@ref IpIntelligence_Examples_GettingStarted_Console_Index)
- [Web Integration Examples](@ref IpIntelligence_Examples_GettingStarted_Web_Index)
- [Examples Index](@ref IpIntelligence_Examples_Index)

---

## Common use cases


### 🎯 Targeted advertising

Deliver location and device-appropriate advertising based on IP geolocation combined with device characteristics.

### 🌍 Content personalization

Serve location-relevant content (news, language, pricing) while adapting to device capabilities and connection quality.

### ⚡ Performance optimization

Anticipate network characteristics based on ISP and connection type to optimize content delivery and user experience.

### 🛡️ Fraud detection and security

Detect click fraud, suspicious logins, and automated attacks by analyzing IP patterns, locations, and device combinations.

### 🚫 Geographical restrictions

Apply rules that differ by country or region, such as for gambling, content licensing, or data protection law. Check `LocationConfidence` and `IsVPN` first, and ask the visitor for a precise location when the answer is unclear.

### 🗺️ Reverse Geocoding

Convert coordinates to human-readable addresses using our [Reverse Geocoding service](@ref ReverseGeocoding_Overview).

---

## Combined with Device Detection


When you combine IP Intelligence with Device Detection, you get powerful insights:

| Use Case | IP Intelligence | Device Detection | Enhanced Outcome |
|----------|-----------------|------------------|------------------|
| **Responsive Data** | Country | Desktop | Optimize country drop down list to select most likely country |
| **Content Delivery** | Geographic location | Device capabilities | Select optimal CDN endpoint and media format |
| **Advertising** | Location + ISP data | Device properties | Location-relevant ads with device-appropriate formats |
| **Fraud Detection** | IP risk assessment | Device properties | Identify suspicious device/location combinations |
| **eCommerce** | Geographic location | NA | Compare address data to the reported device location |
| **Analytics** | Geographic location | Device capabilities | Enhanced user segmentation and behavior analysis |
