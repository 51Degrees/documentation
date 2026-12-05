@page PipelineApi_Examples_CustomElement_FlowElement Simple custom flow element

# Introduction

Build a @flowelement that takes a date of birth and returns a star sign. Use this example as a starting point for your own @flowelements.

# Download example

The source code used in this example is available here:
- [C# Visual Studio project](https://github.com/51Degrees/51degrees-dotnet/tree/main/pipeline)
- [Java project](https://github.com/51Degrees/51degrees-java/tree/main/pipeline)
- [PHP project](https://github.com/51Degrees/51degrees-php/tree/main/pipeline)
- [Node.js project](https://github.com/51Degrees/51degrees-node/tree/main/pipeline)

# Dependencies

The @flowelement will need a reference to the @pipeline core package

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{php,PHP}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific dependencies.}
@startsnippet{dotnet}
Create a new console project (.NET Core or Framework) and add a reference to
the `FiftyOne.Pipeline.Core` NuGet package.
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
@startsnippet{php}
Add the `fiftyone.pipeline.core` Composer package as a dependency in composer.json, then load it with `include("../vendor/autoload.php");` in your source.
@endsnippet
@startsnippet{node}
Add the `fiftyone.pipeline.core` npm package as a dependency in package.json, then load it in your source with `require("fiftyone.pipeline.core")`.
@endsnippet
@startsnippet{go}
Add the 51degrees-go pipeline module as a dependency and import its core package:
```go
import "github.com/51Degrees/51degrees-go/pipeline/v4/core"
```
@endsnippet
@startsnippet{rust}
Add the `fiftyone-pipeline-core` crate to the `[dependencies]` section of `Cargo.toml`:
```toml
[dependencies]
fiftyone-pipeline-core = "4.6.2"
```
@endsnippet
@endsnippets


# Data

The @elementdata being added to the @flowdata by this @flowelement is a star sign. So this should
have its own 'getter' in its @elementdata.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{php,PHP}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @elementdata implementation.}
@startsnippet{dotnet}
.NET supports interfaces, so the @elementdata should have a public interface and an internal
concrete implementation with easy 'setters'.

In this example, only one value is populated. So an interface `IStarSign` will extend `IElementData`
to add a 'getter' for it.

@snippet "CustomFlowElement/1. Simple Flow Element/Data/IStarSignData.cs" class

Now the internal implementation of it will implement this 'getter' and add a 'setter' for the @flowelement
to use.

@snippet "CustomFlowElement/1. Simple Flow Element/Data/StarSignData.cs" class

@endsnippet
@startsnippet{java}

Java supports interfaces, so the @elementdata should have a public interface and a package private
concrete implementation with easy 'setters'.

In this example, only one value is populated. So an interface `StarSignData` will extend `ElementData`
to add a 'getter' for it.

@snippet "pipeline.developer-examples.flowelement/src/main/java/pipeline/developerexamples/flowelement/data/StarSignData.java" class

Now the internal implementation of it will implement this 'getter' and add a 'setter' for the @flowelement
to use.

@snippet "pipeline.developer-examples.flowelement/src/main/java/pipeline/developerexamples/flowelement/flowelements/StarSignDataInternal.java" class

Note that this concrete implementation of `StarSignData` sits in the same package as the @flowelement,
not the `StarSignData` interface, as it only needs to be accessible by the @flowelement.
@endsnippet
@startsnippet{php}
PHP's implementation of @elementdata does not require concrete getters for IDE autocompletion, so `elementDataDictionary` can be used.
@endsnippet
@startsnippet{node}
Node's implementation of @elementdata does not require concrete getters for IDE autocompletion, so `elementDataDictionary` can be used.
@endsnippet
@startsnippet{go}
Go does not need a concrete @elementdata type for a single value. The element stores its result in the base @elementdata under a named key and reads it back with the 'Get' method, in the same way PHP and Node.js use a dictionary.
@endsnippet
@startsnippet{rust}
Rust gives the @elementdata its own type so the result can be read back with a strongly-typed accessor. `StarSignData` wraps a `MapElementData` for the dynamic property bag, and adds a 'getter' and a 'setter' for the one value.
```rust
#[derive(Debug, Clone, Default)]
pub struct StarSignData {
    inner: MapElementData,
}

impl StarSignData {
    /// Set the computed star sign.
    pub fn set_star_sign(&mut self, sign: impl Into<String>) {
        self.inner.insert("starsign", sign.into());
    }

    /// The computed star sign, or `None` if it was never set.
    pub fn star_sign(&self) -> Option<&str> {
        self.inner.get_value("starsign").and_then(PropertyValue::as_str)
    }
}

impl ElementData for StarSignData {
    fn get(&self, name: &str) -> Result<PropertyValue, NoValueError> {
        self.inner.get(name)
    }

    fn keys(&self) -> Vec<String> {
        self.inner.keys()
    }

    fn as_any(&self) -> &dyn Any {
        self
    }

    fn as_any_mut(&mut self) -> &mut dyn Any {
        self
    }
}
```
@endsnippet
@endsnippets

# Flow element

Now the actual @flowelement needs to be implemented. For this, the @flowelement's base class
can be used which deals with most of the logic. The @elementproperties,
@evidencekeys and the processing are all that need implementing.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{php,PHP}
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

@snippet "CustomFlowElement/1. Simple Flow Element/FlowElements/SimpleFlowElement.cs" constructor

The `Init` method in this example will simply initialize a list of star signs with the start and end dates of
each star sign and add each to a list of a new class named `StarSign` which has the following simple implementation:

@snippet "CustomFlowElement/1. Simple Flow Element/Data/StarSign.cs" class

Note that the year of the start and end date are both set to 1, as the year should be ignored, but
the year 0 cannot be used in a `DateTime`.

The new `Init` method looks like this:

@snippet "CustomFlowElement/1. Simple Flow Element/FlowElements/SimpleFlowElement.cs" init

Now the abstract methods can be implemented to create a functional @flowelement.

@snippet "CustomFlowElement/1. Simple Flow Element/FlowElements/SimpleFlowElement.cs" class

@endsnippet
@startsnippet{java}

First let's define a class which extends `FlowElementBase` (which partially implements `FlowElement`).
This has the type arguments of `StarSignData` - the interface extending @elementdata which will be 
added to the @flowdata, and  `ElementPropertyMetaData` - as we only need the standard metadata for
@elementproperties.

This needs a constructor matching the `FlowElementBase` class. So it takes a logger, and an
@elementdata factory which will be used to construct a `StarSignData`:

@snippet "pipeline.developer-examples.flowelement/src/main/java/pipeline/developerexamples/flowelement/flowelements/SimpleFlowElement.java" constructor

The `init` method in this example will simply initialize a list of star signs with the start and end dates of
each star sign and add each to a list of a new class named `StarSign` which has the following simple implementation:

@snippet "pipeline.developer-examples.flowelement/src/main/java/pipeline/developerexamples/flowelement/data/StarSign.java" class

Note that the year of the start and end date are both set to 0, as the year should be ignored.

The new `init` method looks like this:

@snippet "pipeline.developer-examples.flowelement/src/main/java/pipeline/developerexamples/flowelement/flowelements/SimpleFlowElement.java" init

Now the abstract methods can be implemented to create a functional @flowelement.

@snippet "pipeline.developer-examples.flowelement/src/main/java/pipeline/developerexamples/flowelement/flowelements/SimpleFlowElement.java" class
@endsnippet
@startsnippet{php}
First let's define a class which extends `flowElement`:

@snippet CustomFlowElement.php declaration

Now the abstract methods can be implemented to create a functional @flowelement.

@snippet CustomFlowElement.php class
@endsnippet
@startsnippet{node}
First let's define a class which extends `flowElement`.

This needs a constructor matching the `flowElement` class which initializes the element:

@snippet simpleEvidenceFlowElement.js constructor

Now the abstract methods can be implemented to create a functional @flowelement.

@snippet simpleEvidenceFlowElement.js class
@endsnippet
@startsnippet{go}
Define a type that embeds `core.BaseElement`, which provides most of the @flowelement logic. The constructor advertises the one @evidencekey the element reads and the one @elementproperty it populates, and 'Process' reads the date of birth and writes the star sign.
```go
// EvidenceDateOfBirth is the Evidence key the element reads.
const EvidenceDateOfBirth = "query.date-of-birth"

// StarSignElement is a simple Flow Element with hard-coded star sign logic.
type StarSignElement struct {
    *core.BaseElement
}

// NewStarSignElement creates the element.
func NewStarSignElement() *StarSignElement {
    e := &StarSignElement{BaseElement: core.NewBaseElement("starsign", core.NewWhitelistFilter(EvidenceDateOfBirth), nil)}
    e.SetProperties([]core.PropertyMetadata{
        {Name: "starsign", Element: e, Category: "Astrology", Available: true},
    })
    return e
}

// Process reads the date of birth from Evidence and writes the star sign.
func (e *StarSignElement) Process(fd core.FlowData) error {
    data := fd.GetOrAdd(e.DataKey(), func(core.FlowData) core.ElementData { return core.NewBaseElementData() })
    raw, ok := fd.Evidence().Get(EvidenceDateOfBirth)
    if !ok {
        data.Set("starsign", "Unknown")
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
Implement `FlowElement` for a type that carries the evidence filter, the property metadata, and the lookup table. The four methods advertise the @evidencekey, publish the @elementproperties, name the data, and do the processing.
```rust
struct SimpleStarSignElement {
    filter: EvidenceKeyFilterWhitelist,
    properties: Vec<PropertyMetaData>,
    boundaries: Vec<StarSignBoundary>,
}

impl SimpleStarSignElement {
    /// The typed key giving strongly-typed access to this element's data.
    const KEY: TypedKey<StarSignData> = TypedKey::new("starsign");

    fn new() -> Self {
        SimpleStarSignElement {
            filter: EvidenceKeyFilterWhitelist::new(["date-of-birth"]),
            properties: vec![PropertyMetaData::new(
                "starsign",
                "starsign",
                PropertyValueType::String,
            )],
            boundaries: STAR_SIGNS.to_vec(),
        }
    }
}

impl FlowElement for SimpleStarSignElement {
    fn process(&self, data: &mut FlowData) -> Result<(), fiftyone_pipeline_core::Error> {
        let date = data.evidence().get("date-of-birth").map(str::to_owned);
        let sign = date
            .as_deref()
            .and_then(parse_day_month)
            .and_then(|(month, day)| star_sign_for(&self.boundaries, month, day))
            .unwrap_or("Unknown")
            .to_owned();
        let star_sign_data = data.get_or_add(Self::KEY, StarSignData::new)?;
        star_sign_data.set_star_sign(sign);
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

Create an @elementbuilder that constructs the @flowelement with a logger and an @elementdata factory. This example has no additional configuration options.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{php,PHP}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @elementbuilder implementation.}
@startsnippet{dotnet}
The @elementbuilder has one important method, and that is `Build`. This returns a new @flowelement
which the @elementbuilder provides with a logger and an @elementdata factory.

The @elementdata factory is implemented in the @elementbuilder class to make use of the same
logger factory.

@snippet "CustomFlowElement/1. Simple Flow Element/FlowElements/SimpleFlowElementBuilder.cs" class

@endsnippet
@startsnippet{java}
The @elementbuilder has one important method, and that is `build`. This returns a new @flowelement
which the @elementbuilder provides with a logger and an @elementdata factory.

The @elementdata factory is implemented in the @elementbuilder class to make use of the same
logger factory.

@snippet "pipeline.developer-examples.flowelement/src/main/java/pipeline/developerexamples/flowelement/flowelements/SimpleFlowElementBuilder.java" class
@endsnippet
@startsnippet{php}
The PHP implementation does not use separate builder classes. Instead the options are provided by optional constructor parameters.
@endsnippet
@startsnippet{node}
The Node implementation does not use separate builder classes. Instead the options are provided by optional constructor parameters.
@endsnippet
@startsnippet{go}
Go does not use a separate builder class for this simple element. The element is created with its constructor, 'NewStarSignElement', and added straight to the @pipelinebuilder. To build it from a configuration file instead, register an element factory under its name (see [Building from configuration](@ref PipelineApi_Concepts_Configuration_Builders_BuildFromConfiguration)).
@endsnippet
@startsnippet{rust}
Rust does not use a separate builder class for this simple element. The element is created with 'SimpleStarSignElement::new', wrapped in an `Arc`, and added straight to the @pipeline builder.
@endsnippet
@endsnippets

# Usage

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{php,PHP}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific usage.}
@startsnippet{dotnet}
This new @flowelement can now be added to a @pipeline and used like:

@snippet "CustomFlowElement/1. Simple Flow Element/Program.cs" usage

to give an output of:
```{bash}
With a date of birth of 18/12/1992, your star sign is Sagittarius.
```
@endsnippet
@startsnippet{java}
This new @flowelement can now be added to a @pipeline and used like:

@snippet "pipeline.developer-examples.flowelement/src/main/java/pipeline/developerexamples/flowelement/Main.java" usage

to give an output of:
```{bash}
With a date of birth of 18/12/1992, your star sign is Sagittarius.
```
@endsnippet
@startsnippet{php}
This new @flowelement can now be added to a @pipeline and used like:

@snippet CustomFlowElement.php usage

To print the star sign of the user.
@endsnippet
@startsnippet{node}
This new @flowelement can now be added to a @pipeline and used like:

@snippet "simpleEvidenceFlowElement.js" usage

To print the star sign of the user.
@endsnippet
@startsnippet{go}
This new @flowelement can now be added to a @pipeline and used like:
```go
pipeline, err := core.NewPipelineBuilder().AddFlowElement(NewStarSignElement()).Build()
if err != nil {
    log.Fatal(err)
}
defer pipeline.Close()

fd := pipeline.CreateFlowData()
fd.AddEvidence(EvidenceDateOfBirth, "1992-12-18")
if err := fd.Process(); err != nil {
    log.Fatal(err)
}
data, _ := fd.Get("starsign")
sign, _ := data.Get("starsign")
fmt.Printf("star sign: %v\n", sign)
```
@endsnippet
@startsnippet{rust}
This new @flowelement can now be added to a @pipeline and used like:
```rust
let pipeline: Arc<Pipeline> = Pipeline::builder()
    .add_element(Arc::new(SimpleStarSignElement::new()))
    .build()?;

let mut data = pipeline.create_flow_data_with(
    Evidence::builder()
        .add("date-of-birth", "18/12/1992")
        .build(),
);
data.process()?;

let sign = data
    .get(SimpleStarSignElement::KEY)
    .and_then(StarSignData::star_sign)
    .unwrap_or("Unknown");
println!("With a date of birth of 18/12/1992, your star sign is {sign}.");
```
@endsnippet
@endsnippets

# Next steps

The example for [Custom On-premise Engine](@ref PipelineApi_Examples_CustomElement_OnPremise) shows how you can extend the functionality of this **flow element** to use a @datafile.

The **flow element** can also be upgraded to use evidence supplied by the client, as shown in the [Custom Client-Side Evidence](@ref PipelineApi_Examples_CustomElement_ClientSideEvidence) example.

To delegate the processing and logic to a cloud service, refer to the [Custom Cloud Engine](@ref PipelineApi_Examples_CustomElement_Cloud) example.
