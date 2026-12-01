# Cheatsheet

A quick reference of everything that can be configured. Details are in
the other vignettes.

## A minimal script

``` r

library(argitect)
argitect(
    "input=s#",   "Input file.",
    "threads=i",  "Number of threads.",
    "verbose+|v", "Verbosity."
)
```

``` bash
Rscript foo.R data.txt --threads 8 -vv
```

## Specification

    name[|alias...]=[mode][type][suffix]

| Code | Meaning              |
|------|----------------------|
| `i`  | integer              |
| `f`  | numeric              |
| `s`  | character            |
| `l`  | logical              |
| `$`  | scalar (the default) |
| `#`  | positional           |
| `@`  | vector               |
| `%`  | hash (named list)    |

| Suffix      | Meaning                         |
|-------------|---------------------------------|
| `{2,4}`     | between 2 and 4 values          |
| `{3,}`      | at least 3 values               |
| `{,3}`      | at most 3 values                |
| `{foo,bar}` | a fixed set of keys             |
| `?`         | optional, no default (`vcf=s?`) |
| `+`         | counting (`verbose+`)           |
| `!`         | logical, negatable (`verbose!`) |

## From a specification to a value

| Specification     | Command line                  | R value              |
|-------------------|-------------------------------|----------------------|
| `number=i`        | `--number 4`                  | `4L`                 |
| `cutoff=f`        | `--cutoff 0.01`               | `0.01`               |
| `genome=s`        | `--genome hg19`               | `"hg19"`             |
| `verbose!`        | `--verbose` / `--no-verbose`  | `TRUE` / `FALSE`     |
| `verbose+`        | `-vv` / `--verbose 2` / `-v0` | `2L` / `2L` / `0L`   |
| `vcf=s?`          | omitted / `--vcf a.vcf`       | absent / `"a.vcf"`   |
| `tag=s@`          | `--tag a b c`                 | `c("a","b","c")`     |
| `coord=i@{x,y}`   | `--coord x=1 y=2`             | `c(x=1L, y=2L)`      |
| `param=s%{foo=i}` | `--param foo=1`               | `list(foo=1L)`       |
| `input=s#`        | `Rscript foo.R data.txt`      | `"data.txt"`         |
| `files=s#{}`      | `Rscript foo.R a.txt b.txt`   | `c("a.txt","b.txt")` |

Aliases are separated by a bar (`length|size=i`). Single-letter aliases
are also the short flags, and a single-letter flag can be bundled
(`-abc`).

## Validators

``` r

argitect(..., validate = list(genome = validate_enum(c("hg19", "hg38"))))
```

| Validator | Checks |
|----|----|
| `validate_enum(c("hg19","hg38"))` | allowed values (suggests a close one) |
| `validate_range(c(1, 64))` | numeric range |
| `validate_pattern("^[A-Za-z_]+$")` | regular expression |
| `validate_file(extensions = ".bam")` | file exists, readable, extension |
| `validate_dir(must_exist = FALSE, create = TRUE)` | directory |
| `validate_table(required = "sample", types = c(n = "numeric"))` | table columns ([`read.table()`](https://rdrr.io/r/utils/read.table.html) arguments can be added) |
| `validate_bed(nlines = 1000)` | the first BED records |
| [`validate_genomic_regions()`](../reference/validate.md) | `chr1:1-100` syntax |
| `validate_exclude("bam")` | two options are mutually exclusive |
| `validate_pair("r2")` | two options are given together |
| `validate_dependencies("mode")` | the other option is required too |
| `validate_le("max")` / `validate_ge("min")` | comparison with another option |
| `validate_one_of(c("vcf","bam"))` | at least one of them |
| `validate_compose(f1, f2)` | chain several validators for one option |

Several validators can be combined with `validate_compose(f1, f2)`,
checked in the order given (the first failure is reported). A validator
returns `NULL` (or `TRUE`, or a length-zero vector) when the value is
fine, and a message when it is not:

``` r

validate = list(size = function(name, value) {
    if(value <= 10) NULL else paste0("'--", name, "' should be <= 10.")
})
```

A cross-argument validator declares a third argument `values`.

## Transforms

``` r

argitect(..., transform = list(input = transform_glob()))
```

| Transform | Rewrites |
|----|----|
| `transform_glob(extensions = ".txt")` | wildcards into a file list |
| `transform_range(prefix = "chr")` | `1-3` into `1, 2, 3` (and `--foo 1-10` is `1:10` for `foo=i@`) |
| `transform_chr_sort(prefix = "chr")` | chromosomes into genomic order |
| [`transform_upper()`](../reference/transform.md) / [`transform_lower()`](../reference/transform.md) | case |
| [`transform_trim()`](../reference/transform.md) | surrounding whitespace |
| `transform_replace("[0-9]", "")` | regular expression |
| [`transform_normalize_path()`](../reference/transform.md) | absolute paths |
| [`transform_sort()`](../reference/transform.md) / [`transform_unique()`](../reference/transform.md) | sort / deduplicate |
| `transform_compose(f1, f2)` | chain several transforms for one option |

Transforms run before the validators. A transform is a function of
`(name, value)` that returns the new value; several of them can be
chained with `transform_compose(f1, f2)`, applied in the order given.

## Directives

Every directive has the form `@name=file`; `file` is a path, or
`-`/`stdin` and `-`/`stdout`.

| Directive | Does |
|----|----|
| `@import_json=conf.json` (alias `@import`) | read all parameters from JSON |
| `@import_yaml=conf.yaml` | read all parameters from YAML |
| `@export_json[=file]` (alias `@export`) | write the effective parameters |
| `@export_yaml[=file]` | write the effective parameters |
| `@template_json_schema[=file]` | JSON Schema |
| `@template_nf_core[=file]` | nf-core `nextflow_schema.json` |
| `@template_galaxy[=file]` | Galaxy tool wrapper |
| `@template_snakemake[=file]` | Snakemake rule |
| `@template_nextflow[=file]` | Nextflow process |
| `@template_cwl[=file]` | Common Workflow Language tool |
| `@wrapper[=file]` | shell wrapper script |
| `@show_directives` (alias `@show`) | list the directives |
| `@env[=prefix]` | read parameters from the environment |

An import needs a file. The export, template and wrapper directives
print to the terminal when no file is given.

A directive without a value (`@export`, `@env`, `@show`) is only taken
when it is the last token and its name matches exactly; escape it
(`'\@export'`) when a literal string is needed.

## Configuration files

``` bash
Rscript foo.R @import_json=conf.json
Rscript foo.R --threads 8 @export=params.json
Rscript foo.R @import_json=params.json        # replay the recorded run
```

| Specification | JSON                        | YAML                  |
|---------------|-----------------------------|-----------------------|
| `arg=i`       | `{"arg": 1}`                | `arg: 1`              |
| `arg=i@`      | `{"arg": [1, 2]}`           | `arg: [1, 2]`         |
| `arg=i@{x,y}` | `{"arg": {"x": 1, "y": 2}}` | `arg: {x: 1, "y": 2}` |
| `arg=i%`      | `{"arg": {"x": 1, "y": 2}}` | `arg: {x: 1, "y": 2}` |
| `arg=i#{}`    | `{"arg": [1, 2]}`           | `arg: [1, 2]`         |
| `verbose!`    | `{"verbose": true}`         | `verbose: true`       |

In YAML, quote `y`, `Y`, `yes`, `no`, `on` and `off`, which YAML 1.1
reads as logical values (a chromosome named `Y` is a common case).

## Environment variables

``` bash
export ARGITECT_THREADS=8 ARGITECT_TAG=a,b,c ARGITECT_VERBOSE=yes
Rscript foo.R @env
```

The prefix is `argitect_options("env_prefix")` (default `"ARGITECT_"`)
and can be set per call with `@env=MYAPP_`. The lookup ignores the case.
The command line wins over the environment, and an import replaces both.

## Global options

``` r

argitect_options("help_width" = c(100, 45))
```

| Option | Default | Meaning |
|----|----|----|
| `config` | `c("bundling","no_ignore_case")` | parser behaviour |
| `help_style` | `"one-column"` | `"one-column"` or `"two-column"` |
| `help_width` | `c(90, 40)` | total width and first-column width |
| `value_sep` | `"auto"` | separator of multiple values |
| `env_prefix` | `"ARGITECT_"` | prefix of the environment variables |
| `version_meta` | `TRUE` | `--version` also prints R and package versions |
| `template_tag` | `"<CODE>"` | placeholder of the help template |
| `end_of_options` | `"--"` | token that stops the parsing (`""` disables it) |

## Behaviour

- `--help` and `--version` are added automatically; defining `help` or
  `version` in the specification replaces them.
- `--` stops the parsing: everything after it is left to the script (it
  is neither parsed nor assigned to a positional argument). The token is
  set by `argitect_options("end_of_options")`.
- An unknown option is reported with a close match
  (`Unknown option: '--nmuber'. Did you mean '--number'?`), followed by
  the usage message, and the script exits with status 127.
- Values are exported to `envir` (by default
  [`parent.frame()`](https://rdrr.io/r/base/sys.parent.html)) as
  variables named after the first specification name.
