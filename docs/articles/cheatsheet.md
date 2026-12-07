# Cheatsheet

A quick reference of everything that can be configured. Details are in
the corresponding vignettes.

## A minimal script

``` r

library(argitect)
argitect(
    "input=s#",  "Input file.",
    "threads=i", "Number of threads.",
    "verbose!",  "Verbosity."
)
```

    ~\> Rscript foo.R data.txt --threads 8 --verbose

## Specification

There are mainly two types of specifications where one only needs option
names to be specified, and the other needs values after the option names
in the command-line.

### Logical and counting options

The format of the specification is:

    name[|alias...][marker]

| Marker | Meaning            |
|--------|--------------------|
| `!`    | logical, negatable |
| `?`    | the same as `!`    |
| `+`    | counting           |

Examples are:

    verbose!      --verbose
                  --no-verbose 
                  -verbose
                  --!verbose

    # there is also a built-in option `version` which makes the flag `v` 
    # can not be uniquely mapped to an option, so here we need to explicitely 
    # add `v` as an alias name of `verbose`. 
    verbose|v!    -v
                  --no-v
                  -no-v
                  -!v

In the R environment, `verbose` is an logical scalar.

`verbose|v`, `verbose|v?`, `verbose|v=l` are identical to `verbose|v!`,
but only for internal compatibility and not suggested to use.

For the counting option:

    verbose|v+    --verbose --verbose --verbose
                  -v -v -v
                  -vvv
                  -v3
                  -no-verbose
                  --verbose=3
                  --verbose 3

In the R environment, the corresponding counting variable `verbose` is
an integer scalar, adding one `--verbose` or its aliases, substracting
one `--no-verbose` or its aliases, with minimal value to 0.

`verbose|v+=i`, `verbose|v=i+` (mode only `i`) is identical to
`verbose|v+`, but only for internal compatibility and not suggested to
use. If the R object `verbose` is already defined before
[`argitect()`](../reference/argitect.md), `verbose` is redefined to the
counting variable.

Every negation form of a logical switch is accepted, so `--no-verbose`,
`--not-verbose`, `--verbose!` and `--!verbose` all set it to `FALSE`,
with a one-letter alias the same holds for `-v`, `-no-v` and `-!v`.

### Name-value options

The format is:

    name[|alias...][marker]=[mode][type][range]

| Marker | Meaning         |
|--------|-----------------|
| `?`    | optional option |

| Mode | Meaning |
|----|----|
| `i` | integer, also accepts extended integer notation: `0x`/`0X` hexadecimal, `0b`/`0B` binary, `0`/`0o`/`0O` octal (e.g. `0123`) |
| `f` | numeric |
| `s` | character |
| `l` | logical, mostly internal, use `!` marker instead, see the previous sub-section |

| Type | Meaning              |
|------|----------------------|
| `$`  | scalar (the default) |
| `#`  | positional           |
| `@`  | vector               |
| `%`  | hash (named list)    |

| Range | Meaning |
|----|----|
| `{3}` | exactly 3 values |
| `{2,4}` | between 2 and 4 values |
| `{3,}` | at least 3 values |
| `{,3}` | at most 3 values |
| [`{}`](https://rdrr.io/r/base/Paren.html) | one or more values |
| `{foo,bar}` | a fixed set of keys (a named vector for `@`) |
| `{foo,bar,}` | a fixed set of keys plus any other key |
| `{foo|bar}` | the same key under multiple names |

Following are the examples:

| Specification | Command line | R value |
|----|----|----|
| `number=i` | `--number 4` | `4L` |
| `cutoff=f` | `--cutoff 0.01` | `0.01` |
| `genome=s` | `--genome hg19` | `"hg19"` |
| `length|size=i` | `--length 4` / `--size 4` | `4L` |
| `vcf?=s` | omitted / `--vcf a.vcf` | `NULL` / `"a.vcf"` |
| `tag=s@` | `--tag a b c` | `c("a","b","c")` |
| `tag=i@{}` | `--tag 1` | `1L` |
| `tag=i@{3}` | `--tag 1 2 3` / `--tag 1-3` | `c(1L, 2L, 3L)` |
| `tag=i@{2,4}` | `--tag 1 2` | `c(1L, 2L)` |
| `tag=i@{3,}` | `--tag 1 2 3 4` | `c(1L, 2L, 3L, 4L)` |
| `tag=i@{,3}` | `--tag 1 2` | `c(1L, 2L)` |
| `coord=i@{x,y}` | `--coord x=1 y=2` | `c(x = 1L, y = 2L)` |
| `coord=i@{x,y,}` | `--coord x=1 y=2 foo=3` | `c(x = 1L, y = 2L, foo = 3L)` |
| `coord=i@{x|y}` | `--coord x=1` / `--coord y=1` | `c(x = 1L)` |
| `param=i%` | `--param a=1 b=2` | `list(a = 1L, b = 2L)` |
| `param=i%{}` | `--param a=1 b=2` | `list(a = 1L, b = 2L)` |
| `size=i#` | `Rscript foo.R 10` | `10L` |
| `files=s#{}` | `Rscript foo.R a.txt b.txt` | `c("a.txt","b.txt")` |
| `files=s#{2,4}` | `Rscript foo.R a.txt b.txt` | `c("a.txt","b.txt")` |
| `pair=s#{a,b}` | `Rscript foo.R 1 2` | `c(a = "1", b = "2")` |

Aliases are separated by a bar (`length|size=i`). Single-letter aliases
are also the short flags, and a single-letter flag can be bundled
(`-abc`).

When an option receives multiple values (a vector or a hash), besides
putting all values after a single option name, it can be written as a
list of repeated option specifications where each one only accepts one
single value:

    tag=i@    --tag 1 --tag 2 --tag 3        # tag = 1:3
    tag=i%    --tag a=1 --tag b=2 --tag c=3  # tag = list(a = 1, b = 2, c = 3)

For scalar specification, only the last one is used if multiple
specification is called.

    tag=i     --tag 1 --tag 2 --tag 3         # tag = 3L

Several ways to specify the optional option.

1.  the variable `foo` is already defined and has a value, then the
    corresponding option `foo` has a default value and is optional to
    specify in the command-line.

``` r

foo = 1L
argitect("foo=i", "Foo")
```

Adding a `?` marker has the identical effect.

``` r

foo = 1L
argitect("foo?=i", "Foo")
```

2.  the variable `foo` is not defined, then in the specification in
    [`argitect()`](../reference/argitect.md), the `?` marker must be
    explicitely added.

``` r

argitect("foo?=i", "Foo")
```

Then if `foo` is not specified, it has a value of `NULL`.

3.  create the `foo` object but with `NULL` value. This has the same
    effect as scenario 2.

``` r

foo = NULL
argitect("foo=i", "Foo")
# or 
argitect("foo?=i", "Foo")
```

### Sub-argument

A hash (`%`) can declare its sub-arguments, each with its own mode and
type, and `{...}` on a vector or a positional argument declares a fixed
set of names.

The syntax for sub-arguments is

    [mode]%{name[|alias...][marker]=[mode][type][range]}

Mode of sub-argument is inherited from its parent if not specified.
Sub-arguments only accept type of `$`, `#` and `@`. Other specification
settings of sub-arguments are basically the same as arguments.

Examples are:

[TABLE]

When a sub-argument accepts a vector of values, the values must be
quoted if the separator is `;`, or `|`:

    --arg bar="1;2;3"
    --arg bar="1|2|3"
    --arg bar="1 2 3"

Note although for vector-mode `@` and `#`, a list of keys are also
allowed, such as `coord=i@{x,y}`, `pair=i#{a,b}`, but they are not
sub-arguments. They are simply element names in the corresponding
vectors.

## Validators

``` r

argitect(..., validate = list(genome = validate_enum(c("hg19", "hg38"))))
```

| Validator | Checks |
|----|----|
| `validate_enum(c("hg19","hg38"))` | allowed values |
| `validate_range(c(1, 64))` | numeric range |
| `validate_pattern("^[A-Za-z_]+$")` | regular expression |
| `validate_file(extensions = ".bam")` | file exists, readable, extension |
| `validate_dir(must_exist = FALSE, create = TRUE)` | directory |
| `validate_table(required = "sample", types = c(n = "numeric"))` | table columns |
| [`validate_bed()`](../reference/validate.md) | the BED format |
| [`validate_genomic_regions()`](../reference/validate.md) | `chr1:1-100` syntax |
| `validate_exclude("bam")` | two options are mutually exclusive |
| `validate_group("r2")` | a group of options are given together |
| `validate_dependencies("mode")` | the other option is required too |
| `validate_one_of(c("vcf","bam"))` | at least one of them |
| `validate_le("max")` / `validate_ge("min")` | comparison with another option |
| `validate_compose(validate1(), validate2())` | chain several validators for one option |

All these validation functions are actually validator generators,
meaning these `validate_*()` functions return functions with a unified
interface of

``` r

function(name, value) { ... }
# or 
function(name, value, values) { ... } # cross-argument validation
```

So a self-defined validator should implement one of these two interfaces
where the validator returns `NULL` (or `TRUE`, or a length-zero vector)
when the value is fine, and a message when it is not, e.g.:

``` r

validate = list(size = function(name, value) {
    if(value <= 10) NULL else paste0("'--", name, "' should be <= 10.")
})
```

Command-line options can be optional, the behaviour of cross-arguments
validations ([`validate_exclude()`](../reference/validate.md),
[`validate_pair()`](../reference/validate.md),
[`validate_dependencies()`](../reference/validate.md),
[`validate_one_of()`](../reference/validate.md),
[`validate_le()`](../reference/validate.md) and
[`validate_ge()`](../reference/validate.md)) is explained as follows.

If none of variables `a` and `b` is predefined, then for the validation
`list(a = validate_exclude("b"))`,

    a=i, b=i     --a 1 --b 1  fail
                 --a 1        `b` is mandatory
    a?=i, b?=i   --a 1 --b 1  fail
                 --a 1        pass

If `a` and `b` have default values, `a = 1; b = 1` (the same if `NULL`
is assigned as the value),

    a=i, b=i     --a 1 --b 1  fail
                 --a 1        pass
    a?=i, b?=i   --a 1 --b 1  fail
                 --a 1        pass

To summarize, the validation fails only when `--a` and `--b` are both
specified in the command-line.

If none of variables `a` and `b` is predefined, then for the validation
`list(a = validate_group("b"))`,

    a=i, b=i     --a 1 --b 1  pass
                 --a 1        `b` is mandatory
                 --b 1        `a` is mandatory
    a?=i, b?=i   --a 1 --b 1  pass
                 --a 1        fail
                 --b 1        fail

If `a` and `b` have default values, `a = 1; b = 1` (cannot be `NULL`),

    a=i, b=i     --a 1 --b 1  pass
                 --a 1        pass
                 --b 1        pass
    a?=i, b?=i   --a 1 --b 1  pass
                 --a 1        pass
                 --b 1        pass

[`validate_group()`](../reference/validate.md) passes when all options
in the group are specified in the command-line or have default values
(non-`NULL`).

`list(a = validate_dependencies(c("b", "c"))` requires `b` and `c` are
all specified if specifying `a`. `list(a = validate_one_of(c("b", "c"))`
requires only one of `b` and `c` is specified when specifying `a`. The
existance of options `b` and `c` can be validated based on whether they
are specified in the command-line or have default values.

`list(a = validate_le("b"))` or `list(a = validate_ge("b"))` requires
the value of `a` should be less or greater than the value of `b`. The
existance of options `b` can be validated based on whether it is
specified in the command-line or has a default value.

## Transforms

``` r

argitect(..., transform = list(input = transform_glob()))
```

| Transform | Rewrites |
|----|----|
| [`transform_glob()`](../reference/transform.md) | wildcards into a file list (e.g. `--file *.txt`) |
| `transform_range(prefix = "chr")` | `1-3` into `1, 2, 3`, `chr1-3` into `chr1, chr2, chr3` |
| `transform_chr_sort(prefix = "chr")` | chromosomes into genomic order |
| [`transform_upper()`](../reference/transform.md) / [`transform_lower()`](../reference/transform.md) | case |
| [`transform_trim()`](../reference/transform.md) | surrounding whitespace |
| `transform_replace("[0-9]", "")` | regular expression |
| [`transform_normalize_path()`](../reference/transform.md) | absolute paths |
| [`transform_sort()`](../reference/transform.md) / [`transform_unique()`](../reference/transform.md) | sort / deduplicate |
| `transform_compose(f1, f2)` | chain several transforms for one option |

Transforms run before the validators.

All these transform functions are actually transformer generators,
meaning these `transform_*()` functions return functions with a unified
interface of

``` r

function(name, value) { 
    ... 
    return(new_value)
}
```

that returns the transformed value.

## Directives

Every directive has the form `@name=file`. `file` is a path, or
`-`/`stdin` and `-`/`stdout`.

| Directive | Does |
|----|----|
| `@import_json=conf.json` (alias `@import`) | read all parameters from JSON |
| `@import_yaml=conf.yaml` | read all parameters from YAML |
| `@export_json[=file]` (alias `@export`) | write the effective parameters |
| `@export_yaml[=file]` | write the effective parameters |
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

## Configuration files

`@import_json` and `@import_yaml` read option settings from a JSON or a
YAML file.

    ~\> Rscript foo.R @import_json=conf.json 

All the option configurations can be exported via `@export_json` and
`@export_yaml` directives.

    ~\> Rscript foo.R @export=params.json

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

In YAML, quote `y`, `Y`, `yes`, `no`, `on` and `off`, which YAML 1.1
reads as logical values (a chromosome named `Y` is a common case).

## Environment variables

``` bash
~\> export ARGITECT_THREADS=8 ARGITECT_TAG=a,b,c ARGITECT_VERBOSE=yes ARGITECT_ARG="foo=1,2 bar=a,b"
~\> Rscript foo.R @env
```

[TABLE]

The prefix is `argitect_options("env_prefix")` (default `"ARGITECT_"`)
and can be set per call with `@env=MYAPP_`. The lookup ignores the case.

For both configuration files and systme environment variables,
individual options can still be specified and have the highest priority.

    ~\> Rscript foo.R --threads 2 @import_json=conf.json 
    ~\> Rscript foo.R --threads 2 @env 

`@import_*` and `@env` can not be used simultaneously.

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
| `template_tag` | `"<CODE>"` | placeholder of the help template |
| `end_of_options` | `"--"` | token that stops the parsing (`""` disables it) |

\
\
\
\
\
\
