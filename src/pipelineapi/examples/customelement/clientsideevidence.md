@page PipelineApi_Examples_CustomElement_ClientSideEvidence Custom engine using client-side evidence

# Introduction

This example takes the very simple @flowelement described in the
[simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement), and adds
a JavaScript @property to use @clientsideevidence. 

The [simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement) uses @evidence already available to the server. This example sends JavaScript to the browser to collect @evidence.

# Download example

The source code used in this example is available here:
- [C# Visual Studio project](https://github.com/51Degrees/51degrees-dotnet/tree/main/pipeline)
- [Java project](https://github.com/51Degrees/51degrees-java/tree/main/pipeline)
- [Node.js project](https://github.com/51Degrees/51degrees-node/tree/main/pipeline)

# Dependencies

The @flowelement will need a dependency on the @pipeline core package

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific dependencies.}
@startsnippet{dotnet}
The only dependency needed for .NET is the `FiftyOne.Pipeline.Core` NuGet package.
@endsnippet
@startsnippet{java}
The only dependency needed for Java is the `pipeline.core` Maven package from `com.51degrees`.
To include this, add the following to the `<dependencies>` section of the project's `pom.xml`:
```{xml}
<dependency>
    <groupId>com.51degrees</groupId>
    <artifactId>pipeline.core</artifactId>
    <version>4.5.128</version>
</dependency>
```
@endsnippet
@startsnippet{node}
Add the `fiftyone.pipeline.core` npm package as a dependency in package.json, then load it with `require("fiftyone.pipeline.core")` in your source.
@endsnippet
@startsnippet{go}
Import the core package for the @flowelement, the engines package for the no-value helper, and the web package for the @webintegration that serves the client-side JavaScript:
```go
import (
    "github.com/51Degrees/51degrees-go/pipeline/v4/core"
    "github.com/51Degrees/51degrees-go/pipeline/v4/engines"
    "github.com/51Degrees/51degrees-go/pipeline/v4/web"
)
```
@endsnippet
@startsnippet{rust}
The @flowelement needs the `fiftyone-pipeline-core` crate. Serving the client-side JavaScript also uses the web integration crates (`fiftyone-pipeline-web` and a server adapter such as `fiftyone-pipeline-web-axum`).
@endsnippet
@endsnippets


# Data

The @elementdata being added to the @flowdata by this @flowelement is a star sign. So this should
have its own 'getter' in its @elementdata. The additional @property containing the JavaScript to
get the date of birth is also added using the appropriate type.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @elementdata implementation.}
@startsnippet{dotnet}
.NET supports interfaces, so the @elementdata should have a public interface and an internal
concrete implementation with easy 'setters'.

In this example, values for star sign and JavaScript are populated. So an interface `IStarSign`
will extend `IElementData` to add a 'getter' for it.

@snippet "CustomFlowElement/3. Client-side evidence/ClientSideEvidence.Shared/Data/IStarSignData.cs" class

Now the internal implementation of it will implement this 'getter' and add a 'setter' for the @flowelement
to use.

@snippet "CustomFlowElement/3. Client-side evidence/ClientSideEvidence.Shared/Data/StarSignData.cs" class

@endsnippet
@startsnippet{java}
Java supports interfaces, so the @elementdata should have a public interface and a package private
concrete implementation with easy 'setters'.

In this example, values for star sign and JavaScript are populated. So an interface `StarSignData`
will extend `ElementData` to add a 'getter' for it.

@snippet pipeline.developer-examples.clientside-element/src/main/java/fiftyone/pipeline/developerexamples/clientsideelement/data/StarSignData.java class

Now the internal implementation of it will implement this 'getter' and add a 'setter' for the @flowelement
to use.

@snippet pipeline.developer-examples.clientside-element/src/main/java/fiftyone/pipeline/developerexamples/clientsideelement/flowelements/StarSignDataInternal.java class


Note that this concrete implementation of `StarSignData` sits in the same package as the @flowelement,
not the `StarSignData` interface, as it only needs to be accessible by the @flowelement.
@endsnippet
@startsnippet{node}
Node's implementation of @elementdata does not require concrete getters for IDE autocompletion, so `elementDataDictionary` can be used.
@endsnippet
@startsnippet{go}
Go stores the result in the base @elementdata, as in the [simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement). The extra JavaScript value is stored with the `core.JavaScript` type, which is what tells the JavaScript builder to bundle it for the client.
@endsnippet
@startsnippet{rust}
Rust reuses the `StarSignData` type from the [simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement). It already carries a 'setter' for the JavaScript value, which stores the snippet as a `PropertyValue::JavaScript` so the JavaScript builder bundles it:
```rust
/// Set the client-side JavaScript that gathers the birth date.
pub fn set_dob_javascript(&mut self, javascript: impl Into<String>) {
    self.inner.insert(
        "dobjavascript",
        PropertyValue::JavaScript(javascript.into()),
    );
}
```
@endsnippet
@endsnippets

# JavaScript

The client-side JavaScript for this example will be fairly simple. It will create a popup asking the user
to enter their date of birth. It will then store the date of birth in a cookie named 'date-of-birth' and
reload the page with the new cookie present. 

The JavaScript to do this looks like:
```{js}
// Ask the user for their data of birth.
var dob = window.prompt('Enter your date of birth.','dd/mm/yyyy');
if (dob != null) {
    // Store it in a cookie.
    document.cookie='date-of-birth='+dob;
    // Reload the page with the new cookie.
    location.reload();
}
```

# Flow element

Now the actual @flowelement needs to be implemented. For this, the @flowelement's base class
can be used which deals with most of the logic. The @elementproperties,
@evidencekeys and the processing are all that need implementing.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @flowelement implementation.}
@startsnippet{dotnet}
First let's define a class which extends `FlowElementBase` (and partially implements `IFlowElement`).
This has the type arguments of `IStarSignData` - the interface extending @elementdata which will be 
added to the @flowdata, and  `IElementPropertyMetaData` - as we only need the standard metadata for
@elementproperties.

This needs a constructor matching the `FlowElementBase` class. So it takes a logger, and an
@elementdata factory which will be used to construct an `IStarSignData`:

@snippet "CustomFlowElement/3. Client-side evidence/ClientSideEvidence.Shared/FlowElements/SimpleClientSideElement.cs" constructor

The `Init` method in this example will simply initialize a list of star signs with the start and end dates of
each star sign and add each to a list of a new class named `StarSign` which has the following simple implementation:

@snippet "CustomFlowElement/3. Client-side evidence/ClientSideEvidence.Shared/Data/StarSign.cs" class

Note that the year of the start and end date are both set to 1, as the year should be ignored, but
the year 0 cannot be used in a `DateTime`.

The new `Init` method looks like this:

@snippet "CustomFlowElement/3. Client-side evidence/ClientSideEvidence.Shared/FlowElements/SimpleClientSideElement.cs" init

Now the abstract methods can be implemented to create a functional @flowelement.

@snippet "CustomFlowElement/3. Client-side evidence/ClientSideEvidence.Shared/FlowElements/SimpleClientSideElement.cs" class

@endsnippet
@startsnippet{java}

First let's define a class which extends `FlowElementBase` (which partially implements `FlowElement`).
This has the type arguments of `StarSignData` - the interface extending @elementdata which will be 
added to the @flowdata, and  `ElementPropertyMetaData` - as we only need the standard metadata for
@elementproperties.

This needs a constructor matching the `FlowElementBase` class. So it takes a logger, and an
@elementdata factory which will be used to construct a `StarSignData`:

@snippet pipeline.developer-examples.clientside-element/src/main/java/fiftyone/pipeline/developerexamples/clientsideelement/flowelements/SimpleClientSideElement.java constructor

The `init` method in this example will simply initialize a list of star signs with the start and end dates of
each star sign and add each to a list of a new class named `StarSign` which has the following simple implementation:

@snippet pipeline.developer-examples.clientside-element/src/main/java/fiftyone/pipeline/developerexamples/clientsideelement/data/StarSign.java class

Note that the year of the start and end date are both set to 0, as the year should be ignored.

The new `init` method looks like this:

@snippet pipeline.developer-examples.clientside-element/src/main/java/fiftyone/pipeline/developerexamples/clientsideelement/flowelements/SimpleClientSideElement.java init

Now the abstract methods can be implemented to create a functional @flowelement.

@snippet pipeline.developer-examples.clientside-element/src/main/java/fiftyone/pipeline/developerexamples/clientsideelement/flowelements/SimpleClientSideElement.java class

@endsnippet
@startsnippet{node}

First let's define a class which extends `flowElement`.

This needs a constructor matching the `flowElement` class:

@snippet clientSideEvidenceFlowElement.js constructor

Now the abstract methods can be implemented to create a functional @flowelement.

@snippet clientSideEvidenceFlowElement.js class

@endsnippet
@startsnippet{go}
The element declares the `dobjavascript` @property alongside `starsign`, and links the two with `EvidenceProperties` so the star sign is known to depend on the client-gathered value. When the date of birth is not yet available, 'Process' sets the JavaScript snippet and leaves the star sign as a no-value; once the client has supplied it, the sign is computed.
```go
const dobJavaScript = `var d = (document.cookie.match(/(?:^|; )51D_date-of-birth=([^;]*)/)||[])[1];` +
    `if (d) { document.cookie = "51D_date-of-birth=" + d; }`

// ClientSideStarSignElement determines a star sign, or asks the client for the
// date of birth via a JavaScript Property when it is not yet available.
type ClientSideStarSignElement struct {
    *core.BaseElement
}

// NewClientSideStarSignElement creates the element.
func NewClientSideStarSignElement() *ClientSideStarSignElement {
    e := &ClientSideStarSignElement{BaseElement: core.NewBaseElement(
        "starsign", core.NewWhitelistFilter(evidenceDateOfBirth), nil)}
    e.SetProperties([]core.PropertyMetadata{
        {Name: "starsign", Element: e, Category: "Astrology", Available: true,
            EvidenceProperties: []string{"starsign.dobjavascript"}},
        {Name: "dobjavascript", Element: e, Category: "Astrology", Available: true},
    })
    return e
}

// Process either returns the star sign or a JavaScript snippet to gather the
// date of birth from the client.
func (e *ClientSideStarSignElement) Process(fd core.FlowData) error {
    data := fd.GetOrAdd(e.DataKey(), func(core.FlowData) core.ElementData { return core.NewBaseElementData() })
    raw, ok := fd.Evidence().Get(evidenceDateOfBirth)
    if !ok {
        // Ask the client to gather the value; the star sign has no value yet.
        data.Set("dobjavascript", core.JavaScript(dobJavaScript))
        data.Set("starsign", engines.NoValue[string]("Awaiting date of birth from client-side JavaScript."))
        return nil
    }
    dob, err := starsign.ParseDate(fmt.Sprintf("%v", raw))
    if err != nil {
        return err
    }
    data.Set("starsign", starsign.SignForDate(dob.Month(), dob.Day()))
    return nil
}
```
@endsnippet
@startsnippet{rust}
The element publishes two properties: `starsign`, and `dobjavascript` typed as `PropertyValueType::JavaScript`, which is what makes the JavaScript builder bundle it into the client script. When the date-of-birth cookie is absent, 'process' emits the prompt snippet and leaves the sign Unknown; when it is present, the sign is computed and the JavaScript cleared.
```rust
struct SimpleClientSideElement {
    filter: EvidenceKeyFilterWhitelist,
    properties: Vec<PropertyMetaData>,
}

impl SimpleClientSideElement {
    const KEY: TypedKey<StarSignData> = TypedKey::new("starsign");

    fn new() -> Self {
        SimpleClientSideElement {
            filter: EvidenceKeyFilterWhitelist::new(["cookie.date-of-birth"]),
            properties: vec![
                PropertyMetaData::new("starsign", "starsign", PropertyValueType::String),
                // Declaring the property as JavaScript-typed is what makes the
                // JavaScript builder bundle it into 51Degrees.core.js.
                PropertyMetaData::new("dobjavascript", "starsign", PropertyValueType::JavaScript),
            ],
        }
    }
}

impl FlowElement for SimpleClientSideElement {
    fn process(&self, data: &mut FlowData) -> Result<(), fiftyone_pipeline_core::Error> {
        let parsed = data
            .evidence()
            .get("cookie.date-of-birth")
            .and_then(parse_day_month);

        let star_sign_data = data.get_or_add(Self::KEY, StarSignData::new)?;
        match parsed.and_then(|(month, day)| star_sign_for(&STAR_SIGNS, month, day)) {
            Some(sign) => {
                star_sign_data.set_star_sign(sign);
                star_sign_data.set_dob_javascript("");
            }
            None => {
                star_sign_data.set_star_sign("Unknown");
                star_sign_data.set_dob_javascript(
                    "var dob = window.prompt('Enter your date of birth.', 'dd/mm/yyyy');\
                     if (dob != null) { document.cookie = 'date-of-birth=' + dob; \
                     location.reload(); }",
                );
            }
        }
        Ok(())
    }

    fn data_key(&self) -> &str {
        "starsign"
    }

    fn evidence_key_filter(&self) -> &dyn EvidenceKeyFilter {
        &self.filter
    }

    fn properties(&self) -> &[PropertyMetaData] {
        &self.properties
    }
}
```
@endsnippet
@endsnippets


# Builder

Now the @flowelement needs one final thing, an @elementbuilder to construct it.
This only needs to provide the @flowelement with a logger and an @elementdata factory -
as this example has no extra configuration options.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @elementbuilder implementation.}
@startsnippet{dotnet}
The @elementbuilder has one important method, and that is `Build`. This returns a new @flowelement
which the @elementbuilder provides with a logger and an @elementdata factory.

The @elementdata factory is implemented in the @elementbuilder class to make use of the same
logger factory.

@snippet "CustomFlowElement/3. Client-side evidence/ClientSideEvidence.Shared/FlowElements/SimpleClientSideElementBuilder.cs" class

@endsnippet
@startsnippet{java}
The @elementbuilder has one important method, and that is `build`. This returns a new @flowelement
which the @elementbuilder provides with a logger and an @elementdata factory.

The @elementdata factory is implemented in the @elementbuilder class to make use of the same
logger factory.

@snippet pipeline.developer-examples.clientside-element/src/main/java/fiftyone/pipeline/developerexamples/clientsideelement/flowelements/SimpleClientSideElementBuilder.java class

@endsnippet
@startsnippet{node}
The Node implementation does not use separate builder classes. Instead the options are provided by optional constructor parameters.
@endsnippet
@startsnippet{go}
Go does not use a separate builder class. The element is created with its constructor, `NewClientSideStarSignElement`, and added straight to the @pipeline.
@endsnippet
@startsnippet{rust}
Rust does not use a separate builder class. The element is created with `SimpleClientSideElement::new`, wrapped in an `Arc`, and added straight to the @pipeline.
@endsnippet
@endsnippets

# Usage

As this example gathers its @evidence using client-side JavaScript, it will need to be run in
a web environment. Using a @webintegration will mean that the @flowelement can be added, and the
client-side JavaScript automatically run.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific usage.}
@startsnippet{dotnet}
Using an ASP.NET Core project (full example included in the source), a [pipeline configuration](@ref PipelineApi_Concepts_Configuration_Builders_BuildFromConfiguration) file can be
added to the 'appsettings.json' to load the new @flowelement and a 'JavaScriptBuilderElement' to
include the client-side JavaScript:
```{json}
{
  ...
  "PipelineOptions": {
    "Elements": [
      {
        "BuilderName": "SimpleClientSideElement"
      },
      {
        "BuilderName": "JavaScriptBuilderElement"
      }
    ]
  }
}
```

Then a simple view can be added which includes '51Degrees.core.js' to run the JavaScript, and displays
the message which is passed from the controller:
```{html}
@{
    ViewData["Title"] = "Home Page";
}

<script type="application/javascript"  src="~/51Degrees.core.js"></script>

<div class="row">
    @ViewData["message"]
</div>
```

The message is constructed in the controller in the same way as in the [previous example](@ref PipelineApi_Examples_CustomElement_FlowElement):

@snippet "CustomFlowElement/3. Client-side evidence/ClientSideEvidence.MVC/Controllers/HomeController.cs" usage

@endsnippet
@startsnippet{java}
Using a Spring MVC project (full example included in the source), a [pipeline configuration](@ref PipelineApi_Concepts_Configuration_Builders_BuildFromConfiguration) file
can be added to load the new @flowelement and a 'JavaScriptBuilderElement' to include the client-side
JavaScript:
```{xml}
<PipelineOptions>
    <Elements>
        <Element>
            <BuilderName>SimpleClientSideElement</BuilderName>
        </Element>
        <Element>
            <BuilderName>JavaScriptBuilderElement</BuilderName>
        </Element>
    </Elements>
</PipelineOptions>
```

Then a simple view can be added which includes '51Degrees.core.js' to run the JavaScript, and displays
the star sign which is passed from the controller:
```{html}
<%@ page language="java" contentType="text/html; charset=ISO-8859-1"
    pageEncoding="ISO-8859-1"%>
<!DOCTYPE html PUBLIC "-//W3C//DTD HTML 4.01 Transitional//EN" "http://www.w3.org/TR/html4/loose.dtd">
<html>
<head>
<meta http-equiv="Content-Type" content="text/html; charset=ISO-8859-1">
<title>Example page</title>
<script src="/simple-clientside-element-mvc/51Degrees.core.js"></script>
</head>
<body>
    <p>${message}</p>
</body>
</html>
```
The message is constructed in the controller in the same way as in the [previous example](@ref PipelineApi_Examples_CustomElement_FlowElement):

@snippet controller/ExampleController.java class

@endsnippet
@startsnippet{node}
Using a simple HTTP server, create a pipeline containing the new @flowelement.
```{js}
let pipeline = new FiftyOnePipelineCore.pipelineBuilder()
    .add(astrology)
    .build();
```

Then a simple view can be added which includes the JavaScript to run, and displays
the star sign which is passed from the controller:
```{html}
<h1>Starsigns</h1>

${flowData.astrology.starSign ? "<p>Your starsign is " + flowData.astrology.starSign + " </p>" : "<p>Add your date of birth to get your starsign</p>"}

${flowData.astrology.hemisphere ? "<p>Look at the " + flowData.astrology.hemisphere + " hemisphere stars tonight</p>" : ""}

<form><label for='dateOfBirth'>Date of birth</label><input type='date' name='dateOfBirth' id='dateOfBirth'><input type='submit'></form>

<script>

${js}

</script>
```
The message is constructed and returned:

@snippet clientSideEvidenceFlowElement.js usage
@endsnippet
@startsnippet{go}
Assemble the @pipeline with the @webintegration and mount its middleware on an HTTP server. The middleware serves '/51Degrees.core.js' (the bundled client JavaScript) and the JSON endpoint the client posts the gathered date of birth back to. The application handler reads the result from the @flowdata with `web.FromContext`:
```go
pipeline, err := web.AssemblePipeline(web.PipelineConfig{}, NewClientSideStarSignElement())
if err != nil {
    log.Fatal(err)
}
defer pipeline.Close()

mw := web.NewMiddleware(pipeline)
app := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
    if fd, ok := web.FromContext(r.Context()); ok {
        if d, err := fd.Get("starsign"); err == nil {
            sign, _ := d.Get("starsign")
            fmt.Fprintf(w, "Your star sign is %v.", sign)
        }
    }
})
log.Fatal(http.ListenAndServe(":3000", mw.Handler(app)))
```
The served page includes the client script so the prompt runs in the browser:
```html
<script type="application/javascript" src="/51Degrees.core.js"></script>
```
@endsnippet
@startsnippet{rust}
Build the web @pipeline and register its endpoints and middleware onto the server. The default web options enable the client-side endpoints, so '/51Degrees.core.js' and the JSON callback are mounted. The home handler reads the processed star sign from the request's @flowdata:
```rust
let web = WebPipeline::build(
    vec![Arc::new(SimpleClientSideElement::new())],
    WebIntegrationOptions::default(),
)?;

let state = FiftyOneState::from_web_pipeline(&web);
let app = register(Router::new().route("/", get(home)), state);
```
The home page includes the client script so the prompt runs in the browser:
```html
<script type="application/javascript" src="/51Degrees.core.js"></script>
```
@endsnippet
@endsnippets
