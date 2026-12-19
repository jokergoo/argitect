# Import, export and template directives

------------------------------------------------------------------------

One of the major purpose of developing command-line interface is to
integrate into automatic workflows. Besides the ordinary options,
**argitect** supports a small set of `@` *directives* that read from a
configuration file or from the system environment, export the complete
set of configurations, and generate templates for commonly used workflow
frameworks.

For example, for the following specification,

``` r

library(argitect)
argitect(
    "counts=s#", "File of count matrix.",
    "threads=i", "Number of threads.",
    "genome=s",  "Reference genome."
)
cat("counts =", counts, "\n")
cat("threads =", threads, "\n")
cat("genome =", genome, "\n")
```

all directives can be printed via:

    Rscript foo.R @show_directives

    Directives

      @import_json=file  (alias: @import)
          Read parameters from a JSON file (the command line wins).
      @import_yaml=file
          Read parameters from a YAML file (the command line wins).
      @export_json[=file]  (alias: @export)
          Write the effective parameters as JSON.
      @export_yaml[=file]
          Write the effective parameters as YAML.
      @env[=prefix]
          Read parameters from system environment variables.
      @template_nf_core[=file]
          Write an nf-core style nextflow_schema.json.
      @template_galaxy[=file]
          Write a Galaxy tool wrapper.
      @template_snakemake[=file]
          Write a Snakemake rule skeleton.
      @template_nextflow[=file]
          Write a Nextflow process skeleton.
      @template_cwl[=file]
          Write a Common Workflow Language tool.
      @wrapper[=file]
          Write a shell wrapper script.
      @show_directives  (alias: @show)
          Show this message.

    `file` is a path, `-`/`stdin` and `-`/`stdout`. An 'import' needs a file, while
    the 'export', 'template' and 'wrapper' directives print to the terminal when no
    file is given. Names with a value may be abbreviated as long as the abbreviation
    is unique.

## Import configurations via files

The command-line arguments can be presented in a JSON file or a YAML
file, and imported by the `@import_json=` or `@import_yaml=` directives.

In the JSON file, keys are the argument names:

    {
      "counts": "counts.tsv",
      "threads": 8,
      "genome": "hg19"
    }

    ~\> Rscript foo.R @import_json=conf.json

    counts = counts.tsv 
    threads = 8 
    genome = hg19 

A YAML file works in the same way:

    counts: counts.tsv
    threads: 8
    genome: hg19

    ~\> Rscript foo.R @import_yaml=conf.yaml

    counts = counts.tsv 
    threads = 8 
    genome = hg19 

The JSON and YAML syntax for different argument specifications are
listed in the next table.

| Specification | JSON | YAML |
|----|----|----|
| `arg=i` | `{"arg": 1}` | `arg: 1` |
| `arg=i@` | `{"arg": [1, 2]}` | `arg: [1, 2]` |
| `arg=i@{x,y}` | `{"arg": {"x": 1, "y": 2}}` | `arg: {x: 1, "y": 2}` |
| `arg=i%` | `{"arg": {"x": 1, "y": 2}}` | `arg: {x: 1, "y": 2}` |
| `arg=i%{x=@,y!}` | `{"arg": {"x": [1, 2], "y": true}}` | `arg: {x: [1, 2], "y": true}` |
| `arg=i%{x=#{},y=s}` | `{"arg": {"x": [1, 2], "y": "a"}}` | `arg: {x: [1, 2], "y": "a"}` |
| `arg=i#{}` | `{"arg": [1, 2]}` | `arg: [1, 2]` |
| `verbose!` | `{"verbose": true}` | `verbose: true` |
| `verbose+` | `{"verbose": 2}` | `verbose: 2` |

The name for positional argument needs to be explicitely specified (it
becomes the same as `@`). Counting options should be specified as
integers (it becomes the same as `=i`.

In YAML, quote `y`, `Y`, `yes`, `no`, `on` and `off`, which YAML 1.1
reads as logical values (a chromosome named `Y` is a common case).

Individual options can be specified in the command-line which have
higher priority than the one in the configuration file.

    Rscript foo.R --threads 2 --genome mm10 @import_json=conf.json

    counts = counts.tsv 
    threads = 2 
    genome = mm10 

The configuration file can be supplied from standard input.

    ~\> cat conf.json | Rscript foo.R @import_json=-
    ~\> cat conf.json | Rscript foo.R @import_json=stdin

## Import configurations via environment variables

When directive `@env` is turned on, arguments are looked up from system
environment variables. The variable names are encoded as
`prefix_optname`. The default prefix is `ARGITECT_` and names for the
environment variables are case insensitive. So for the previous example,
in the command-line, it can be specified as:

    ~\> export ARGITECT_COUNTS="count.txt" ARGITECT_THREADS=10 ARGITECT_GENOME=hg19
    ~\> Rscript foo.R @env

    counts = count.txt 
    threads = 10 
    genome = hg19 

Individual options can also be specified to overwrite the ones from
environment variables.

    ~\> Rscript foo.R --threads 2 @env

Prefix can be set as a value after `@env`, or set in the R script by
e.g. `argitect_options("env_prefix" = "APP_")`.

    ~\> export APP_COUNTS="count.txt" APP_THREADS=10 APP_GENOME=hg19
    ~\> Rscript foo.R @env=APP_

How to set the values of environment variables for different argument
specifications are listed in the next table (assuming the prefix is
`ARGITECT_`).

[TABLE]

Just be careful with those special characters in shell (`;`, `|`, and
whitespace). If you want them to be normal characters, remember to quote
the whole string.

## Export parameters

All command-line options with their values (i.e. from the command-line,
from the environment, or from the defaults) can be exported by directive
`@export_json` and `@export_yaml`.

    ~\> Rscript foo.R --counts counts.tsv --threads 8 --genome hg19 @export_json=params.json

With no value after `@export_json` prints to the standard output.

    ~\> Rscript foo.R --counts counts.tsv --threads 8 --genome hg19 @export_json

    {
      "counts": "counts.tsv",
      "threads": 8,
      "genome": "hg19"
    }

Export in YAML format.

    ~\> Rscript foo.R --counts counts.tsv --threads 8 --genome hg19 @export_yaml

    counts: counts.tsv
    threads: 8
    genome: hg19

## Templates for workflow frameworks

To seamlessly integrate into modern workflow frameworks, **argitect**
provides several `@template_*` directives to generate
templates/skeletons of configuration files. Validation can also be set
in [`argitect()`](../reference/argitect.md) so that ranges of values are
also automatically generated in the configuration templates.

``` r

argitect(
    "counts=s#", "Count matrix.",
    "outdir?=s", "Output directory.",
    "threads?=i", "Number of threads.",
    "genome?=s", "Reference genome.",
    validate = list(
        counts  = validate_file(must_exist = FALSE, extensions = ".tsv"),
        outdir  = validate_dir(must_exist = FALSE),
        threads = validate_range(c(1, 64)),
        genome  = validate_enum(c("hg19", "hg38", "mm10"))
    )
)
```

### nf-core schema

`@template_nf_core=` writes the same information in the layout of an
nf-core `nextflow_schema.json`:

    {
      "$schema": "https://json-schema.org/draft/2020-12/schema",
      "$id": "https://example.com/nextflow_schema.json",
      "title": "tool pipeline parameters",
      "description": "Parameters generated by argitect from tool.",
      "type": "object",
      "$defs": {
        "input_output_options": {
          "title": "Input/output options",
          "type": "object",
          "description": "Define where the pipeline should find input data and save output data.",
          "properties": {
            "counts": {
              "description": "Count matrix.",
              "type": "string",
              "format": "file-path"
            },
            "outdir": {
              "description": "Output directory.",
              "type": "string",
              "format": "directory-path"
            }
          }
        },
        "other_parameters": {
          "title": "Other parameters",
          "type": "object",
          "description": "Options for the analysis step.",
          "properties": {
            "threads": {
              "description": "Number of threads.",
              "type": "integer",
              "minimum": 1,
              "maximum": 64
            },
            "genome": {
              "description": "Reference genome.",
              "type": "string",
              "enum": [
                "hg19",
                "hg38",
                "mm10"
              ]
            }
          }
        }
      },
      "allOf": [
        {
          "$ref": "#/$defs/input_output_options"
        },
        {
          "$ref": "#/$defs/other_parameters"
        }
      ],
      "required": [
        "counts"
      ]
    }

### Galaxy

`@template_galaxy=` writes a skeleton of a Galaxy tool wrapper. Input
files become `data` parameters, an enumeration becomes a `select`
parameter, and a range becomes the bounds of an `integer` parameter:

    <?xml version="1.0"?>
    <!-- generated by argitect from tool -->
    <tool id="tool" name="tool" version="0.1.0" profile="22.05">
      <description>tool</description>
      <command detect_errors="exit_code"><![CDATA[
        Rscript '$__tool_directory__/tool' \
          '$counts' \
          --outdir '$outdir' \
          --threads '$threads' \
          --genome '$genome'
      ]]></command>
      <inputs>
        <param name="counts" type="data" format="tsv" label="Count matrix."/>
        <param name="outdir" type="text" optional="true" label="Output directory."/>
        <param name="threads" type="integer" min="1" max="64" label="Number of threads."/>
        <param name="genome" type="select" label="Reference genome.">
          <option value="hg19">hg19</option>
          <option value="hg38">hg38</option>
          <option value="mm10">mm10</option>
        </param>
      </inputs>
      <!-- TODO: declare <outputs> and <tests> -->
    </tool>

The `<outputs>` and `<tests>` sections are not part of the command-line
declaration, so they are left as a comment to be filled in by hand.

### Snakemake

`@template_snakemake=` writes a rule skeleton with a `params` block that
already contains the argument names, defaults and the `--name` calls:

    # generated by argitect from tool
    # TODO: fill in the input/output sections
    rule tool:
        input:
        output:
        params:
            counts = config.get("counts", None),
            outdir = config.get("outdir", None),
            threads = config.get("threads", None),
            genome = config.get("genome", None),
        threads: config.get("threads", 1),
        shell:
            "Rscript scripts/tool --counts {params.counts} --outdir {params.outdir} --threads {params.threads} --genome {params.genome}"

### Nextflow

`@template_nextflow=` writes a process skeleton, together with a
`params` block:

    // generated by argitect from tool
    // TODO: fill in the input/output sections
    process TOOL {
        input:
        output:
        script:
        """
        Rscript ${projectDir}/bin/tool \
            --counts ${params.counts} \
            --outdir ${params.outdir} \
            --threads ${params.threads} \
            --genome ${params.genome}
        """
    }

    params {
        counts = null
        outdir = null
        threads = null
        genome = null
    }

## The wrapper directive

The `@wrapper` directive generates a simple helper shell script, then
the explicite call of `Rscript` can be ommited.

    $/> Rscript foo.R @wrapper=foo.sh
    $/> Rscript foo.R @wrapper           # print to the terminal

    #!/usr/bin/env bash
    # generated by argitect
    exec Rscript --vanilla "script.R" "$@"

Then the script can be run as:

    ./foo.sh ...
    # instead of Rscript foo.R ...

\
\
\
\
\
