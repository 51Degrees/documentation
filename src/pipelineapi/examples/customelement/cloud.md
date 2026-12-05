@page PipelineApi_Examples_CustomElement_Cloud Custom cloud engine

# Introduction

Extend the @flowelement from the [simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement) to run its processing in a Cloud Service.

Instead of the data being stored locally and processing being carried out by the @flowelement
directly, as demonstrated in the [simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement),
this example will call a Cloud Service to perform the required functionality.

# Download example

The source code used in this example is available here:
- [C# Visual Studio project](https://github.com/51Degrees/51degrees-dotnet/tree/main/pipeline/Examples/CustomFlowElement/4.%20Cloud%20Engine)
- [Java project](https://github.com/51Degrees/51degrees-java/tree/main/pipeline/pipeline.developer-examples/pipeline.developer-examples.cloud-engine)

# Dependencies

The @aspectengine will need a dependency on the @pipeline engines package, and cloud request engine package

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific dependencies.}
@startsnippet{dotnet}
The dependencies needed for .NET are the `FiftyOne.Pipeline.Engines` and
`FiftyOne.Pipeline.CloudRequestEngine` NuGet packages.
@endsnippet
@startsnippet{java}
The dependencies needed for Java are the `pipeline.engines` and `pipeline.cloudrequestengine` Maven packages from `com.51degrees`.
To include them, add the following to the `<dependencies>` section of the project's `pom.xml`:
```{xml}
<dependency>
    <groupId>com.51degrees</groupId>
    <artifactId>pipeline.cloudrequestengine</artifactId>
    <version>4.5.128</version>
</dependency>
<dependency>
    <groupId>com.51degrees</groupId>
    <artifactId>pipeline.engines</artifactId>
    <version>4.5.128</version>
</dependency>
```
@endsnippet
@startsnippet{go}
Go's cloud engine uses the engines package and the two cloud packages: the cloud request engine that calls the service, and the cloud aspect engine base that reads the response:
```go
import (
    "github.com/51Degrees/51degrees-go/pipeline/v4/core"
    "github.com/51Degrees/51degrees-go/pipeline/v4/engines"
    "github.com/51Degrees/51degrees-go/pipeline/v4/cloud/requestengine"
    "github.com/51Degrees/51degrees-go/pipeline/v4/cloud/aspectengine"
)
```
@endsnippet
@startsnippet{rust}
The star-sign aspect engine needs the `fiftyone-pipeline-core` crate. The cloud request engine that calls the service is the `fiftyone-pipeline-cloud-request-engine` crate; the example stubs that engine so it runs offline with no resource key.
@endsnippet
@endsnippets



# Data

The @elementdata implemented in the previous example can now be upgraded to implement an
@aspectdata.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @aspectdata implementation.}
@startsnippet{dotnet}
Instead of implementing `IElementData`, the `IStarSignData` will now implement `IAspectData`
which extends `IElementData`.

@snippet "CustomFlowElement/4. Cloud Engine/Data/IStarSignData.cs" class

Now the internal implementation of it will implement a 'getter' and add a 'setter' for `StarSign` in the
same way as the [previous example](@ref PipelineApi_Examples_CustomElement_FlowElement).

@snippet "CustomFlowElement/4. Cloud Engine/Data/StarSignData.cs" class

@endsnippet
@startsnippet{java}
Instead of implementing `ElementData`, the `StarSignData` will now implement `AspectData`
which extends `ElementData`.

@snippet pipeline.developer-examples.cloud-engine/src/main/java/pipeline/developerexamples/cloudengine/data/StarSignData.java class

Now the internal implementation of it will implement a 'getter' and add a 'setter' for `StarSign` in the
same way as the [previous example](@ref PipelineApi_Examples_CustomElement_FlowElement).

@snippet pipeline.developer-examples.cloud-engine/src/main/java/pipeline/developerexamples/cloudengine/flowelements/StarSignDataInternal.java class

Note that this concrete implementation of `StarSignData` sits in the same package as the @aspectengine,
not the `StarSignData` interface, as it only needs to be accessible by the @aspectengine.
@endsnippet
@startsnippet{go}
In Go the @aspectdata embeds `engines.BaseAspectData`, as in the [on-premise engine example](@ref PipelineApi_Examples_CustomElement_OnPremise):
```go
// StarSignData is the typed Element Data produced from the cloud response.
type StarSignData struct {
    *engines.BaseAspectData
}
```
@endsnippet
@startsnippet{rust}
Rust reuses the `StarSignData` type from the [simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement) for the aspect engine's result.
@endsnippet
@endsnippets


# Aspect engine

Now the actual @aspectengine needs to be implemented. For this, the class from the
[previous example](@ref PipelineApi_Examples_CustomElement_FlowElement) will now implement the
[cloud aspect engine's](@ref PipelineApi_Concepts_FlowElements_CloudEngine) base class.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @aspectengine implementation.}
@startsnippet{dotnet}
First let's change the class to extend `CloudAspectEngineBase`. This has the type arguments of
`IStarSignData` - the interface extending @aspectdata which will be added to the @flowdata, and 
`IAspectPropertyMetaData` - instead of `IElementPropertyMetaData`.

The existing constructor needs to change to match the `CloudAspectEngineBase` class.

The constructor will also take a `CloudRequestEngine` instance to get the available properties
from.

@snippet "CustomFlowElement/4. Cloud Engine/FlowElements/SimpleCloudEngine.cs" constructor

Now the abstract methods can be implemented to create a functional @aspectengine.

@snippet "CustomFlowElement/4. Cloud Engine/FlowElements/SimpleCloudEngine.cs" class

@endsnippet
@startsnippet{java}
First let's change the class to extend `CloudAspectEngineBase`. This has the type arguments of
`StarSignData` - the interface extending @aspectdata which will be added to the @flowdata, and 
`AspectPropertyMetaData` - instead of `ElementPropertyMetaData`.

The existing constructor needs to change to match the `CloudAspectEngineBase` class.

The constructor will also take a `CloudRequestEngine` instance to get the available properties
from.

@snippet pipeline.developer-examples.cloud-engine/src/main/java/pipeline/developerexamples/cloudengine/flowelements/SimpleCloudEngine.java constructor

Now the abstract methods can be implemented to create a functional @aspectengine.

@snippet pipeline.developer-examples.cloud-engine/src/main/java/pipeline/developerexamples/cloudengine/flowelements/SimpleCloudEngine.java class

@endsnippet
@startsnippet{go}
In Go the engine embeds `aspectengine.BaseCloudAspectEngine`. 'Process' reads the aspect from the JSON the cloud request engine fetched and surfaces the `starsign` @property; it does no detection itself. A failed cloud request is already the request engine's error, so it is not recorded twice.
```go
const aspectKey = "starsign"

// CloudStarSignEngine deserializes the star sign Aspect from the cloud response.
type CloudStarSignEngine struct {
    *aspectengine.BaseCloudAspectEngine
}

// NewCloudStarSignEngine creates the engine.
func NewCloudStarSignEngine() *CloudStarSignEngine {
    e := &CloudStarSignEngine{BaseCloudAspectEngine: aspectengine.NewBaseCloudAspectEngine(aspectKey, nil)}
    e.SetProperties([]core.PropertyMetadata{
        {Name: "starsign", Element: e, Category: "Astrology", Available: true},
    })
    return e
}

// Process parses the star sign Aspect from the cloud JSON.
func (e *CloudStarSignEngine) Process(fd core.FlowData) error {
    aspect, err := aspectengine.ParseAspect(fd, aspectKey)
    if err != nil {
        if e.CloudRequestFailed(fd) {
            return nil
        }
        return err
    }
    data := &StarSignData{BaseAspectData: engines.NewBaseAspectData()}
    data.Set("starsign", aspectengine.PropertyValue[string](aspect, "starsign"))
    fd.GetOrAdd(aspectKey, func(core.FlowData) core.ElementData { return data })
    return nil
}
```
@endsnippet
@startsnippet{rust}
In Rust the aspect engine implements `FlowElement`. Its 'process' reads the JSON the request engine stored in the @flowdata and extracts the `starsign` @property; it depends on the request engine's response, so its own evidence filter is empty. In the example the JSON is parsed minimally and a stubbed request engine stands in for the real `CloudRequestEngine`, so it runs offline.
```rust
struct StarSignCloudEngine {
    filter: EvidenceKeyFilterWhitelist,
    properties: Vec<PropertyMetaData>,
}

impl StarSignCloudEngine {
    const KEY: TypedKey<StarSignData> = TypedKey::new("starsign");

    fn new() -> Self {
        StarSignCloudEngine {
            // The cloud engine reads no request evidence directly; it depends on
            // the request engine's response, so its filter is empty.
            filter: EvidenceKeyFilterWhitelist::new(Vec::<String>::new()),
            properties: vec![PropertyMetaData::new(
                "starsign",
                "starsign",
                PropertyValueType::String,
            )],
        }
    }
}

impl FlowElement for StarSignCloudEngine {
    fn process(&self, data: &mut FlowData) -> Result<(), fiftyone_pipeline_core::Error> {
        // Pull the request engine's response out of the flow data and extract the
        // sign from it. The request engine ran earlier in the pipeline.
        let sign = data
            .get(CloudResponseData::KEY)
            .and_then(CloudResponseData::json)
            .and_then(extract_star_sign_from_json)
            .unwrap_or_else(|| "Unknown".to_owned());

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

Now the @aspectengine needs one final thing, an @elementbuilder to construct it.
This needs to provide the @aspectengine with a logger and an @aspectdata factory as in
the previous example. However, it also now needs a cloud request @aspectengine.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @elementbuilder implementation.}
@startsnippet{dotnet}
As this @aspectengine gets its results from a cloud service, the builder can make use of the logic in the
`CloudAspectEngineBuilderBase`.

@snippet "CustomFlowElement/4. Cloud Engine/FlowElements/SimpleCloudEngineBuilder.cs" class

@endsnippet
@startsnippet{java}
As this @aspectengine gets its results from a cloud service, the builder can make use of the logic in the
`CloudAspectEngineBuilderBase`.

@snippet pipeline.developer-examples.cloud-engine/src/main/java/pipeline/developerexamples/cloudengine/flowelements/SimpleCloudEngineBuilder.java class

@endsnippet
@startsnippet{go}
Go does not use a separate builder class. The engine is created with `NewCloudStarSignEngine` and added to the @pipeline after the cloud request engine.
@endsnippet
@startsnippet{rust}
Rust does not use a separate builder class. The engine is created with `StarSignCloudEngine::new`, wrapped in an `Arc`, and added to the @pipeline after the cloud request engine.
@endsnippet
@endsnippets


# Usage

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific usage.}
@startsnippet{dotnet}
This new @aspectengine can now be added to a @pipeline along with a `CloudRequestEngine`,
and used like:

@snippet "CustomFlowElement/4. Cloud Engine/Program.cs" usage

to give an output of:
```{bash}
With a date of birth of 18/12/1992, your star sign is Sagittarius.
```
@endsnippet
@startsnippet{java}
This new @aspectengine can now be added to a @pipeline along with a `CloudRequestEngine`,
and used like:

@snippet pipeline.developer-examples.cloud-engine/src/main/java/pipeline/developerexamples/cloudengine/Main.java usage

to give an output of:
```{bash}
With a date of birth of 18/12/1992, your star sign is Sagittarius.
```
@endsnippet
@startsnippet{go}
Add a `CloudRequestEngine`, built with a resource key and endpoint, then the cloud engine. In the example a local mock stands in for the 51Degrees cloud; in production the endpoint is `https://cloud.51degrees.com/`.
```go
requestEngine, err := requestengine.NewBuilder().
    SetResourceKey("your-resource-key").
    SetEndpoint("https://cloud.51degrees.com/").
    Build()
if err != nil {
    log.Fatal(err)
}

pipeline, err := core.NewPipelineBuilder().
    AddFlowElement(requestEngine).
    AddFlowElement(NewCloudStarSignEngine()).
    Build()
if err != nil {
    log.Fatal(err)
}
defer pipeline.Close()

fd := pipeline.CreateFlowData()
fd.AddEvidence("query.date-of-birth", "1992-12-18")
if err := fd.Process(); err != nil {
    log.Fatal(err)
}
data, _ := core.Get[*StarSignData](fd)
apv, _ := data.Get("starsign")
sign, _ := apv.(engines.AspectPropertyValue[string]).Value()
fmt.Printf("star sign: %s (via cloud)\n", sign)
```
@endsnippet
@startsnippet{rust}
Add the cloud request engine, then the aspect engine. In production the request engine is the shared `CloudRequestEngine`, configured with a resource key and the cloud endpoint; the example uses a stub in its place so it runs offline.
```rust
let pipeline: Arc<Pipeline> = Pipeline::builder()
    .add_element(Arc::new(StubCloudRequestEngine::new(
        "your-resource-key",
        "https://cloud.51degrees.com/api/v4/",
    )))
    .add_element(Arc::new(StarSignCloudEngine::new()))
    .build()?;

let mut data = pipeline.create_flow_data_with(
    Evidence::builder()
        .add("date-of-birth", "18/12/1992")
        .build(),
);
data.process()?;

let sign = data
    .get(StarSignCloudEngine::KEY)
    .and_then(StarSignData::star_sign)
    .unwrap_or("Unknown");
println!("With a date of birth of 18/12/1992, your star sign is {sign} (via the cloud).");
```
@endsnippet
@endsnippets

# Next steps

The [Custom On-premise Engine](@ref PipelineApi_Examples_CustomElement_OnPremise) example shows you how to build an On-premise Engine to perform the functionality that was executed by the **Cloud Engine** here.
