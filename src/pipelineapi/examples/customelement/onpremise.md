@page PipelineApi_Examples_CustomElement_OnPremise Custom on-premise engine

# Introduction

Extend the @flowelement from the [simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement) with a @datafile to create an @aspectengine.

Instead of storing data statically, as the [simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement)
did, this example will store it in a @datafile which will be loaded and can also be updated.

# Download example

The source code used in this example is available here:
- [C# Visual Studio project](https://github.com/51Degrees/51degrees-dotnet/tree/main/pipeline/Examples/CustomFlowElement/2.%20On%20Premise%20Engine)
- [Java project](https://github.com/51Degrees/51degrees-java/tree/main/pipeline/pipeline.developer-examples/pipeline.developer-examples.onpremise-engine)
- [Node.js project](https://github.com/51Degrees/51degrees-node/blob/main/pipeline/fiftyone.pipeline.engines/examples/onPremiseFlowElement.js)

# Dependencies

The @aspectengine will need a dependency on the @pipeline engines package now as
it is implementing an @aspectengine rather than a @flowelement.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific dependencies.}
@startsnippet{dotnet}
The only dependency needed for .NET is the `FiftyOne.Pipeline.Engines` NuGet package.
@endsnippet
@startsnippet{java}
The only dependency needed for Java is the `pipeline.engines` Maven package from `com.51degrees`.
To include this, add the following to the `<dependencies>` section of the project's `pom.xml`:
```{xml}
<dependency>
    <groupId>com.51degrees</groupId>
    <artifactId>pipeline.engines</artifactId>
    <version>4.5.128</version>
</dependency>
```
@endsnippet
@startsnippet{node}
Add the `fiftyone.pipeline.engines` npm package as a dependency in package.json, then load it with `require("fiftyone.pipeline.engines")` in your source.
@endsnippet
@startsnippet{go}
Go's @aspectengine base classes are in the pipeline engines package, so import it alongside the core package. The data update service, which reloads the @datafile when it changes, is in its own package:
```go
import (
    "github.com/51Degrees/51degrees-go/pipeline/v4/core"
    "github.com/51Degrees/51degrees-go/pipeline/v4/engines"
    "github.com/51Degrees/51degrees-go/pipeline/v4/engines/dataupdate"
)
```
@endsnippet
@startsnippet{rust}
Rust's on-premise engine is built on the same `fiftyone-pipeline-core` crate as the simple element, so no extra dependency is needed beyond the one from the previous example.
@endsnippet
@endsnippets

# Data

The @elementdata implemented in the previous example can now be upgraded to implement an
@aspectdata.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @aspectdata implementation.}
@startsnippet{dotnet}
Instead of implementing `IElementData`, the `IStarSignData` will now implement `IAspectData`
which extends `IElementData`.

@snippet "CustomFlowElement/2. On Premise Engine/Data/IStarSignData.cs" class

Now the internal implementation of it will implement a 'getter' and add a 'setter' for `StarSign` in the
same way as the [previous example](@ref PipelineApi_Examples_CustomElement_FlowElement).

@snippet "CustomFlowElement/2. On Premise Engine/Data/StarSignData.cs" class

@endsnippet
@startsnippet{java}
Instead of implementing `ElementData`, the `StarSignData` will now implement `AspectData`
which extends `ElementData`.

@snippet pipeline.developer-examples.onpremise-engine/src/main/java/pipeline/developerexamples/onpremiseengine/data/StarSignData.java class

Now the internal implementation of it will implement a 'getter' and add a 'setter' for `StarSign` in the
same way as the [previous example](@ref PipelineApi_Examples_CustomElement_FlowElement).

@snippet pipeline.developer-examples.onpremise-engine/src/main/java/pipeline/developerexamples/onpremiseengine/flowelements/StarSignDataInternal.java class

Note that this concrete implementation of `StarSignData` sits in the same package as the @aspectengine,
not the `StarSignData` interface, as it only needs to be accessible by the @aspectengine.
@endsnippet
@startsnippet{node}
Node's implementation of @elementdata does not require concrete getters for IDE autocompletion, so `aspectDataDictionary` can be used.
@endsnippet
@startsnippet{go}
In Go the @aspectdata embeds `engines.BaseAspectData`, which extends the base @elementdata with the aspect behaviour, in place of the `core.NewBaseElementData` the simple element used.
```go
// StarSignData is the Aspect Data produced by the engine.
type StarSignData struct {
    *engines.BaseAspectData
}
```
@endsnippet
@startsnippet{rust}
Rust reuses the `StarSignData` type from the [simple flow element example](@ref PipelineApi_Examples_CustomElement_FlowElement) unchanged. A missing value is represented by the `Option` its `star_sign` accessor returns, so no separate @aspectdata type is needed.
@endsnippet
@endsnippets


# Aspect engine

Now the actual @aspectengine needs to be implemented. For this, the class from the
[previous example](@ref PipelineApi_Examples_CustomElement_FlowElement) will now implement the
@onpremiseengine's base class.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @aspectengine implementation.}
@startsnippet{dotnet}
First let's change the class to extend `OnPremiseAspectEngineBase` (which partially implements
`IOnPremiseAspectEngine`). This has the type arguments of
`IStarSignData` - the interface extending @aspectdata which will be added to the @flowdata, and 
`IAspectPropertyMetaData` - instead of `IElementPropertyMetaData`.

Update the constructor to match `OnPremiseAspectEngineBase`. Add the @datafile path the @aspectengine will read and a path for a temporary @datafile copy, if required.

The constructor will also read the @datafile containing the star signs into memory. This is done in another
method so that it can also be used by the `RefreshData` method when a new @datafile is downloaded (this is not
applicable for this example as star sign data will not change).

@snippet "CustomFlowElement/2. On Premise Engine/FlowElements/SimpleOnPremiseEngine.cs" constructor

The `Init` method in this example will simply read a CSV file with the start and end dates of each
star sign, which looks like:
```{csv}
Aries,21/03,19/04
Taurus,20/04,20/05
Gemini,21/05,20/06
Cancer,21/06,22/07
...
```

and add each to a list of a new class named `StarSign` which has the following simple implementation:

@snippet "CustomFlowElement/2. On Premise Engine/Data/StarSign.cs" class

Note that the year of the start and end date are both set to 1, as the year should be ignored, but
the year 0 cannot be used in a `DateTime`.

The new `Init` method looks like this:

@snippet "CustomFlowElement/2. On Premise Engine/FlowElements/SimpleOnPremiseEngine.cs" init

Now the abstract methods can be implemented to create a functional @aspectengine.

@snippet "CustomFlowElement/2. On Premise Engine/FlowElements/SimpleOnPremiseEngine.cs" class

@endsnippet
@startsnippet{java}
First let's change the class to extend `OnPremiseAspectEngineBase` (which partially implements
`OnPremiseAspectEngine`). This has the type arguments of
`StarSignData` - the interface extending @aspectdata which will be added to the @flowdata, and 
`AspectPropertyMetaData` - instead of `ElementPropertyMetaData`.

The existing constructor needs to change to match the `OnPremiseAspectEngineBase` class. So it takes
the additional arguments of a @datafile path, and a temporary @datafile path. This is  the location of the @datafile
that the @aspectengine will use, and where to make a temporary copy if required.

The constructor will also read the @datafile containing the star signs into memory. This is done in another
method so that it can also be used by the `refreshData` method when a new @datafile is downloaded (this is not
applicable for this example as star sign data is static).

@snippet pipeline.developer-examples.onpremise-engine/src/main/java/pipeline/developerexamples/onpremiseengine/flowelements/SimpleOnPremiseEngine.java constructor

The `init` method in this example will simply read a CSV file with the start and end dates of each
star sign, which looks like:
```{csv}
Aries,21/03,19/04
Taurus,20/04,20/05
Gemini,21/05,20/06
Cancer,21/06,22/07
...
```

and add each to a list of a new class named `StarSign` which has the following simple implementation:

@snippet pipeline.developer-examples.onpremise-engine/src/main/java/pipeline/developerexamples/onpremiseengine/data/StarSign.java class

Note that the year of the start and end date are both set to 0, as the year should be ignored.

The new `init` method looks like this:

@snippet pipeline.developer-examples.onpremise-engine/src/main/java/pipeline/developerexamples/onpremiseengine/flowelements/SimpleOnPremiseEngine.java init

Now the abstract methods can be implemented to create a functional @aspectengine.

@snippet developerexamples/onpremiseengine/flowelements/SimpleOnPremiseEngine.java class

@endsnippet
@startsnippet{node}

First let's change the class to extend `engine`.

The existing constructor needs to change to match the `engine` class. So it takes
the additional argument of a @datafile path. This is  the location of the @datafile
that the @aspectengine will use.

The constructor will also read the @datafile containing the star signs into memory. This is done in another
method so that it can also be used when a new @datafile is downloaded (this is not
applicable for this example as star sign data is static).

@snippet onPremiseFlowElement.js constructor

The `refresh` method in this example will simply read a JSON file with the start and end dates of each
star sign, which looks like:
```{json}
[
    [
        "Aries",
        "21/03",
        "19/04"
    ],
    [
        "Taurus",
        "20/04",
        "20/05"
    ],
    ...
```

and parse into objects.

The new `refresh` method looks like this:

@snippet onPremiseFlowElement.js refresh

Now the abstract methods can be implemented to create a functional @aspectengine.

@snippet onPremiseFlowElement.js class
@endsnippet
@startsnippet{go}
In Go the engine embeds `engines.BaseOnPremiseAspectEngine`. The constructor passes it the @datafile path and the two refresh callbacks the data update service calls, sets a data-source tier, and reads the file once. The ranges are held behind a mutex so a refresh can replace them while requests read them, and 'Process' wraps its result in an `AspectPropertyValue` so a missing value is representable.
```go
// fileRange is the on-disk representation of a star sign date range.
type fileRange struct {
    Name       string `json:"name"`
    StartMonth int    `json:"startMonth"`
    StartDay   int    `json:"startDay"`
    EndMonth   int    `json:"endMonth"`
    EndDay     int    `json:"endDay"`
}

// OnPremiseStarSignEngine determines the star sign using ranges loaded from a
// data file. Its range data can be refreshed at runtime in a thread-safe way.
type OnPremiseStarSignEngine struct {
    *engines.BaseOnPremiseAspectEngine
    mu     sync.RWMutex
    ranges []starsign.Range
}

// NewOnPremiseStarSignEngine builds the engine and loads its initial data file.
func NewOnPremiseStarSignEngine(dataFilePath string) (*OnPremiseStarSignEngine, error) {
    e := &OnPremiseStarSignEngine{}
    e.BaseOnPremiseAspectEngine = engines.NewBaseOnPremiseAspectEngine(
        "starsign",
        core.NewWhitelistFilter(evidenceDateOfBirth),
        nil,
        dataFilePath,
        e.RefreshFromFile,  // reload from the data file
        e.RefreshFromBytes, // reload from an in-memory buffer
    )
    e.SetDataSourceTier("file")
    e.SetProperties([]core.PropertyMetadata{
        {Name: "starsign", Element: e, Category: "Astrology", Available: true},
    })
    if err := e.RefreshFromFile(dataFilePath); err != nil {
        return nil, err
    }
    return e, nil
}

// RefreshFromBytes reloads the date ranges from an in-memory buffer. The data
// update service calls this (and RefreshFromFile, which reads the file first)
// when the data file changes.
func (e *OnPremiseStarSignEngine) RefreshFromBytes(data []byte) error {
    var fileRanges []fileRange
    if err := json.Unmarshal(data, &fileRanges); err != nil {
        return err
    }
    ranges := make([]starsign.Range, len(fileRanges))
    for i, fr := range fileRanges {
        ranges[i] = starsign.Range{
            Name:       fr.Name,
            StartMonth: time.Month(fr.StartMonth),
            StartDay:   fr.StartDay,
            EndMonth:   time.Month(fr.EndMonth),
            EndDay:     fr.EndDay,
        }
    }
    e.mu.Lock()
    e.ranges = ranges
    e.mu.Unlock()
    return nil
}

// Process determines the star sign for the supplied date of birth.
func (e *OnPremiseStarSignEngine) Process(fd core.FlowData) error {
    return e.Execute(fd, func() (engines.AspectData, error) {
        data := &StarSignData{BaseAspectData: engines.NewBaseAspectData()}
        raw, ok := fd.Evidence().Get(evidenceDateOfBirth)
        if !ok {
            data.Set("starsign", engines.NoValue[string]("No date of birth was supplied."))
            return data, nil
        }
        dob, err := starsign.ParseDate(fmt.Sprintf("%v", raw))
        if err != nil {
            return nil, err
        }
        e.mu.RLock()
        ranges := e.ranges
        e.mu.RUnlock()
        data.Set("starsign", engines.NewAspectPropertyValue(starsign.SignForRanges(ranges, dob.Month(), dob.Day())))
        return data, nil
    })
}
```
@endsnippet
@startsnippet{rust}
Rust implements `FlowElement` directly, as in the simple example; the on-premise character is the boundary table read from a @datafile at construction and held behind an `RwLock`, and a `refresh` method that re-reads the file and swaps the table in without the @pipeline being rebuilt.
```rust
struct OnPremiseStarSignEngine {
    filter: EvidenceKeyFilterWhitelist,
    properties: Vec<PropertyMetaData>,
    data_file: PathBuf,
    // The current boundary table, behind an RwLock so a reload can replace it
    // while requests read it.
    boundaries: RwLock<Vec<StarSignBoundary>>,
}

impl OnPremiseStarSignEngine {
    const KEY: TypedKey<StarSignData> = TypedKey::new("starsign");

    // Build the engine from a data file, reading its boundaries immediately.
    fn new(data_file: PathBuf) -> Result<Self> {
        let boundaries = read_boundaries(&data_file)?;
        Ok(OnPremiseStarSignEngine {
            filter: EvidenceKeyFilterWhitelist::new(["date-of-birth"]),
            properties: vec![PropertyMetaData::new(
                "starsign",
                "starsign",
                PropertyValueType::String,
            )
            .with_category("StarSign")],
            data_file,
            boundaries: RwLock::new(boundaries),
        })
    }

    // Re-read the data file, replacing the in-memory boundary table. A real
    // engine calls this from its file-system watcher or auto-update timer.
    fn refresh(&self) -> Result<()> {
        let boundaries = read_boundaries(&self.data_file)?;
        *self.boundaries.write().expect("the boundary lock is not poisoned") = boundaries;
        Ok(())
    }
}

impl FlowElement for OnPremiseStarSignEngine {
    fn process(&self, data: &mut FlowData) -> Result<(), fiftyone_pipeline_core::Error> {
        let date = data.evidence().get("date-of-birth").map(str::to_owned);
        // Compute the sign against the current (reloadable) table; the read lock
        // is released before the element data is borrowed mutably.
        let sign = {
            let boundaries = self.boundaries.read().expect("the boundary lock is not poisoned");
            date.as_deref()
                .and_then(parse_day_month)
                .and_then(|(month, day)| star_sign_for(&boundaries, month, day))
                .unwrap_or("Unknown")
                .to_owned()
        };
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
the previous example. However, it also now needs a data file.

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific @elementbuilder implementation.}
@startsnippet{dotnet}
As this @aspectengine is using a @datafile, the builder can make use of the logic in the
`SingleFileAspectEngineBuilderBase`.

@snippet "CustomFlowElement/2. On Premise Engine/FlowElements/SimpleOnPremiseEngineBuilder.cs" class

@endsnippet
@startsnippet{java}
As this @aspectengine is using a @datafile, the builder can make use of the logic in the
`SingleFileAspectEngineBuilderBase`.

@snippet pipeline.developer-examples.onpremise-engine/src/main/java/pipeline/developerexamples/onpremiseengine/flowelements/SimpleOnPremiseEngineBuilder.java class

@endsnippet
@startsnippet{node}
The Node implementation does not use separate builder classes. Instead the options are provided by optional constructor parameters.
@endsnippet
@startsnippet{go}
Go does not use a separate builder class. The engine is created with its constructor, `NewOnPremiseStarSignEngine`, which takes the @datafile path and reads it. To reload the file when it changes, register the engine with the data update service, which watches the file:
```go
updates := dataupdate.New(nil, nil)
defer updates.Close()
cfg := dataupdate.DefaultConfig()
cfg.Identifier = "starsign"
cfg.DataFilePath = dataFile
if err := updates.Register(engine, "StarSignEngine", cfg); err != nil {
    log.Fatal(err)
}
```
@endsnippet
@startsnippet{rust}
Rust does not use a separate builder class. The engine is created with `OnPremiseStarSignEngine::new(data_file)`, which reads the @datafile, and its `refresh` method re-reads the file to pick up an update.
@endsnippet
@endsnippets


# Usage

@startsnippets
@showsnippet{dotnet,C#}
@showsnippet{java,Java}
@showsnippet{node,Node.js}
@showsnippet{go,Go}
@showsnippet{rust,Rust}
@defaultsnippet{Select a tab to view language specific usage.}
@startsnippet{dotnet}
This new @aspectengine can now be added to a @pipeline and used like:

@snippet "CustomFlowElement/2. On Premise Engine/Program.cs" usage


to give an output of:
```{bash}
With a date of birth of 18/12/1992, your star sign is Sagittarius.
```
@endsnippet
@startsnippet{java}
This new @aspectengine can now be added to a @pipeline and used like:

@snippet pipeline.developer-examples.onpremise-engine/src/main/java/pipeline/developerexamples/onpremiseengine/Main.java usage

to give an output of:
```{bash}
With a date of birth of 18/12/1992, your star sign is Sagittarius.
```
@endsnippet
@startsnippet{node}
This new @aspectengine can now be added to a @pipeline and used like:

@snippet onPremiseFlowElement.js usage

To print the star sign of the user.
@endsnippet
@startsnippet{go}
This new @aspectengine can now be added to a @pipeline and used like:
```go
engine, err := NewOnPremiseStarSignEngine(dataFile)
if err != nil {
    log.Fatal(err)
}
pipeline, err := core.NewPipelineBuilder().AddFlowElement(engine).Build()
if err != nil {
    log.Fatal(err)
}
defer pipeline.Close()

fd := pipeline.CreateFlowData()
fd.AddEvidence(evidenceDateOfBirth, "1992-12-18")
if err := fd.Process(); err != nil {
    log.Fatal(err)
}
data, _ := core.Get[*StarSignData](fd)
apv, _ := data.Get("starsign")
sign, _ := apv.(engines.AspectPropertyValue[string]).Value()
fmt.Printf("star sign: %s\n", sign)
```
@endsnippet
@startsnippet{rust}
This new @aspectengine can now be added to a @pipeline and used like:
```rust
let engine = Arc::new(OnPremiseStarSignEngine::new(data_file)?);
let pipeline: Arc<Pipeline> = Pipeline::builder()
    .add_element(engine.clone() as Arc<dyn FlowElement>)
    .build()?;

let mut data = pipeline.create_flow_data_with(
    Evidence::builder()
        .add("date-of-birth", "18/12/1992")
        .build(),
);
data.process()?;

let sign = data
    .get(OnPremiseStarSignEngine::KEY)
    .and_then(StarSignData::star_sign)
    .unwrap_or("Unknown");
println!("With a date of birth of 18/12/1992, your star sign is {sign}.");

// Reload the data file without rebuilding the pipeline.
engine.refresh()?;
```
@endsnippet
@endsnippets

# Next steps
The [Custom Client-Side Evidence](@ref PipelineApi_Examples_CustomElement_ClientSideEvidence) example shows how you can build a custom engine that can take evidence supplied by the client.
