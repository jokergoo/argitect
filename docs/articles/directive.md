# Import and export directives

------------------------------------------------------------------------

The command line of a script can become long when many parameters are
used, and the exact set of values that produced a result is easy to
lose. Besides the ordinary options, **argitect** understands a small set
of `@` *directives* that read the values from a file, write them out, or
describe the script for other tools.

Every directive has the form `@name=file`, where `file` is a file name,
or `-` and `stdin` for standard input, or `-` and `stdout` for standard
output. An import needs a file, while the export, template and wrapper
directives print to the terminal when no file is given (`@export_json`,
`@template_galaxy`, `@wrapper`). The directives are stripped from the
command line before the options are parsed, so they do not appear in the
specification.

A directive without a value (`@export`, `@env`, `@show`) is only taken
when it is the last token and its name exactly matches a directive, so a
value such as `--sample a @export` is unambiguous. Escape it
(`'\@export'` in a shell) when the literal string is needed. Their names
may be abbreviated as long as the abbreviation is unique
(`@import_j=conf.json` is `@import_json=conf.json`), and
`@show_directives` lists all of them:

``` r

argitect(
    "counts=s#", "Count matrix.",
    "threads=i?", "Number of threads."
)
```

    Directives

      @import_json=file  (alias: @import)
          Read all parameters from a JSON file.

      @import_yaml=file
          Read all parameters from a YAML file.

      @export_json[=file]  (alias: @export)
          Write the effective parameters as JSON and stop.

      @export_yaml[=file]
          Write the effective parameters as YAML and stop.

      @template_json_schema[=file]
          Write a JSON Schema of the parameters.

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

      @env[=prefix]
          Read parameters from environment variables.

    `file` is a path; `-`/`stdin` reads standard input and `-`/`stdout`
    writes standard output. An import needs a file, while the export,
    template and wrapper directives print to the terminal when no file is
    given. A directive without a value ('@export', '@env', '@show') is
    only recognised as the last token, and an escaped '\@export' is a
    plain string. Names with a value may be abbreviated as long as the
    abbreviation is unique.

## Import parameters

`@import_json=` and `@import_yaml=` read *all* parameters from one file,
so that the script is called with a single argument. `@import=` is an
alias of `@import_json=`.

``` r

library(argitect)

argitect(
    "counts=s#", "Count matrix.",
    "threads=i?", "Number of threads.",
    "genome=s?", "Reference genome."
)
if(!is.null(get0("counts"))) print(counts)
if(!is.null(get0("threads"))) print(threads)
if(!is.null(get0("genome"))) print(genome)
```

The file is a JSON object whose keys are the argument names:

    {
      "counts": "counts.tsv",
      "threads": 8,
      "genome": "hg19"
    }

    ~\> Rscript foo.R @import_json=conf.json

    [1] "counts.tsv"
    [1] 8
    [1] "hg19"

A YAML file works in the same way:

    counts: counts.tsv
    threads: 8
    genome: hg19

    [1] "counts.tsv"
    [1] 8
    [1] "hg19"

The values can also be piped into the script, which is convenient inside
a workflow:

    ~\> cat conf.json | Rscript foo.R @import_json=stdin

Note that an import replaces the whole command line: it must be the only
argument besides other directives, and it also replaces the environment
variables that [`argitect()`](../reference/argitect.md) would otherwise
consult.

## Export parameters

`@export_json=` and `@export_yaml=` write the *effective* values (from
the command line, from the environment, or from the defaults) and stop
the script. `@export=` is an alias of `@export_json=`.

``` r

argitect(
    "counts=s#", "Count matrix.",
    "threads=i?", "Number of threads.",
    "genome=s?", "Reference genome."
)
```

    ~\> Rscript foo.R --counts counts.tsv --threads 8 --genome hg19 @export=params.json

    {
      "counts": "counts.tsv",
      "threads": 8,
      "genome": "hg19"
    }

The two directives are complementary: a run can be recorded and replayed
verbatim, without editing the script:

    [1] "counts.tsv"
    [1] 8
    [1] "hg19"

Because the export is a snapshot of the effective values, an optional
argument that was not given appears as `null`, and it stays unset when
the file is imported again.

When no file is given, the values are printed to the terminal, which is
the same as writing `@export=stdout`.

## Templates for workflow frameworks

The same specification can also describe the script to other tools.
These directives need only the specification, so they are handled before
any parsing and no option has to be given.

``` r

argitect(
    "counts=s#", "Count matrix.",
    "outdir=s?", "Output directory.",
    "threads=i?", "Number of threads.",
    "genome=s?", "Reference genome.",
    validate = list(
        counts  = validate_file(must_exist = FALSE, extensions = ".tsv"),
        outdir  = validate_dir(must_exist = FALSE),
        threads = validate_range(c(1, 64)),
        genome  = validate_enum(c("hg19", "hg38", "mm10"))
    )
)
```

### JSON Schema

`@template_json_schema=` writes a JSON Schema of the parameters, which
editors and continuous integration can use to validate the files read by
`@import_json=`:

    {
      "$schema": "https://json-schema.org/draft/2020-12/schema",
      "title": "tool",
      "type": "object",
      "additionalProperties": false,
      "required": [
        "counts"
      ],
      "properties": {
        "counts": {
          "description": "Count matrix.",
          "type": "string"
        },
        "outdir": {
          "description": "Output directory.",
          "type": "string"
        },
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

### nf-core schema

`@template_nf_core=` writes the same information in the layout of an
nf-core `nextflow_schema.json`, where the arguments are grouped into
`$defs` sections:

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

As with Galaxy, the `input`, `output` and container sections describe
the workflow rather than the command line, so they are left for the user
to complete. What the templates do provide is a starting point whose
argument names, types, defaults and constraints always agree with the
parser, because both are generated from the same specification.

## See also

- [`vignette("validate", package = "argitect")`](../articles/validate.md)
  for validating and transforming the values before they are exported.
- [`vignette("argitect", package = "argitect")`](../articles/argitect.md)
  for the specification language.
