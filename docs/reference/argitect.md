# Parse command-line arguments

A pure-R command-line argument parser that reimplements the
functionality of the Perl module `Getopt::Long` without any external
dependency, and additionally supports positional arguments.

## Usage

``` r
argitect(
  ...,
  help_head = NULL,
  help_foot = NULL,
  envir = parent.frame(),
  argv_str = NULL,
  explain = FALSE,
  help_style = argitect_options("help_style"),
  help_width = argitect_options("help_width"),
  value_sep = argitect_options("value_sep"),
  validate = list(),
  transform = list(),
  deprecated = list()
)
```

## Arguments

- ...:

  Argument specifications. They can be given as
  specification-description pairs, or a single text template. See
  Details.

- help_head:

  Head of the help message shown by `--help`.

- help_foot:

  Foot of the help message shown by `--help`.

- envir:

  Environment where default values are looked up and parsed values are
  exported. A list is also accepted and coerced to an environment.

- argv_str:

  A string containing command-line arguments. It is split on whitespace,
  and single or double quotes group a value that contains spaces
  (`--input 'my file.txt'`). Only for testing purposes.

- explain:

  If `TRUE`, print an explanation of each argument specification (its
  format and simple examples) and return without parsing any
  command-line arguments.

- help_style:

  The style of the help message: `"one-column"` or `"two-column"`.

- help_width:

  The width of the help message. A vector of one or two numbers; the
  second number is only used by the two-column style. Defaults to
  `argitect_options("help_width")`.

- value_sep:

  The separator used to split multiple values inside a single
  `name=value` pair for a vector sub-argument. The default `"auto"`
  detects the separator among `","`, `";"`, `":"`, `"|"` and `"/"` by
  picking the one that satisfies the type and count constraints.

- validate:

  A named list of validator functions, one per argument, used to check
  the meaning of a value (allowed values, existing files, mutual
  exclusion, ...). Each function is called as `f(name, value, values)`
  and returns `NULL` when the value is fine, or a character string with
  the error message. See [`validate`](validate.md).

- transform:

  A named list of transform functions, one per argument, that rewrite a
  parsed value before it is validated and exported (for example a
  wildcard expanded to a file list). Each function is called as
  `f(name, value)` and returns the new value. See
  [`transform`](transform.md).

- deprecated:

  A named list of deprecated options, in the form `list(old = "new")`.
  When `old` is given it is replaced by `new` and a warning is emitted.
  Both options have to be declared in the specification with the same
  mode and type.

## Value

Invisibly, a list of the parsed argument objects. Parsed values are also
exported to `envir` as variables named after the first specification
name.

## Details

Each argument specification is `name[|alias...]=spec`. The value part
`spec` consists of an optional *mode* (`i` integer, `f` numeric, `s`
character, `l` logical) and an optional *type* (`$` scalar, `#`
positional, `@` vector, `%` hash), optionally followed by a bracketed
range or sub-argument list. The `i` mode also accepts extended integer
notation: `0x`/`0X` hexadecimal, `0b`/`0B` binary, `0`/`0o`/`0O` octal
(e.g. `0123`), and decimal.

Examples are:

- `"number=i"`: a single integer scalar.

- `"name=s"`: a single character scalar.

- `"length|size=i"`: an integer scalar with two names.

- `"tag=i@"`: an integer vector.

- `"tag=i@{2,}"`: an integer vector with at least two elements.

- `"param=s%"`: name=value pairs with character values.

- `"input=s#"`: one positional argument.

- `"files=s#{}"`: one or more positional arguments.

- `"verbose!"`: a logical option, negatable with `--no-verbose`.

- `"vcf=s?"`: an optional character scalar (no default).

If a variable with the first name already exists in `envir` (and is not
a function), it is used as the default value and the option becomes
optional. Logical options always default to `FALSE`.

Everything after the terminating token is left to the script: it is not
parsed as an option and is not assigned to a positional argument, so
that a script can forward extra arguments (read them with
[`commandArgs()`](https://rdrr.io/r/base/commandArgs.html)). The token
is `"--"` by default and can be changed with
`argitect_options("end_of_options")`; an empty string disables it.

A trailing `?` makes an argument optional without a default value: it
may be omitted, and when it is omitted the variable is `NULL` in `envir`
(so `is.null(vcf)` is `TRUE`). This is what makes
[`validate_exclude()`](validate.md) and [`validate_pair()`](validate.md)
usable for arguments that are not logical switches. A variable that
exists but is `NULL` in the calling environment has the same effect.

### Environment variables

Values are taken from the environment only when the `@env` directive is
given, e.g. `Rscript foo.R @env` or `Rscript foo.R --threads 8 @env`.
When it is given, an argument that was not given on the command line is
looked up in the environment as `<prefix><NAME>`. A bare `@env` uses
`argitect_options("env_prefix")` (default `"ARGITECT_"`), and
`@env=MYAPP_` sets the prefix for that call, so that `min_count` is read
from `ARGITECT_MIN_COUNT` or `MYAPP_MIN_COUNT`. The lookup ignores the
case of the variable name, and the command line always wins. An imported
configuration file (`@import_json`/`@import_yaml`) replaces the
environment entirely.

The value is written like a command-line value:

- a scalar (`i`, `f`, `s`) is used as it is, e.g. `ARGITECT_NUMBER=4`;

- a vector (`@`) is split on `argitect_options("value_sep")`, which by
  default detects `","`, `";"`, `":"`, `"|"` or `"/"`, e.g.
  `ARGITECT_TAG=a,b,c` (a space does not split);

- a named vector (`@{x,y}`) or a hash (`%`) is a list of `key=value`
  pairs separated by `","`, `";"`, `"|"` or `"/"`, e.g.
  `ARGITECT_COORD=x=1,y=2` or `ARGITECT_ARG=foo=1;bar=1.5`;

- a logical (`l`) accepts `true`/`yes`/`1`/`on` and
  `false`/`no`/`0`/`off`;

- a positional argument (`#`) is also taken from the environment, but
  only through its explicit variable name, e.g.
  `ARGITECT_FILES=a.txt,b.txt` (values of a fixed-key positional
  argument are given in key order).

For more details, please refer to the vignette.

### `@` directives

Besides giving every option on the command line, argitect understands a
few `@name=file` directives. `file` is a path, or `-`/`stdin` for
standard input and `-`/`stdout` for standard output; an `@import` needs
a file, while the `@export`, `@template` and `@wrapper` directives print
to the terminal when no file is given.

A directive without a value (`@export`, `@env`, `@show`) is recognised
only when it is the last command-line token and its name exactly matches
a directive (or an alias), so that a value such as `--sample a @export`
is unambiguous. Escape it as `\@export` (in a shell, `'\@export'`) to
force a literal string. A directive with a value
(`@import_json=conf.json`) can be abbreviated as long as the
abbreviation is unique.

- `@import_json=conf.json` (alias `@import=conf.json`) and
  `@import_yaml=conf.yaml` read all parameters from that file, which
  must contain an object whose keys are the argument names. An import
  must be the only command-line argument; it replaces the environment
  lookup.

- `@export_json=params.json` (alias `@export=params.json`) and
  `@export_yaml=params.yaml` write the effective parameters (command
  line, environment or defaults) and stop the script. Use
  `@export_json=stdout` to print them.

- `@template_json_schema=schema.json`, `@template_nf_core=schema.json`,
  `@template_galaxy=tool.xml`, `@template_snakemake=rule.smk`,
  `@template_nextflow=main.nf` and `@template_cwl=tool.cwl` write a
  starting template derived from the specification. Templates only need
  the specification, so they are generated before any parsing.

- `@wrapper=step` writes a shell wrapper that calls the script with all
  its arguments, e.g. a `#!/usr/bin/env bash` script on Unix (made
  executable) or an `@echo off` batch file on Windows.

- `@show_directives` (alias `@show`) prints the help message of the
  directives. It takes no value.

Directive names may be abbreviated as long as the abbreviation is unique
(`@import_j=conf.json` is `@import_json=conf.json`).

    Rscript foo.R @import_json=conf.json
    Rscript foo.R --threads 8 @export=params.json
    Rscript foo.R @template_json_schema=stdout

The `jsonlite` and `yaml` packages are needed for the JSON and YAML
directives, respectively.

### help and version

`--help` and `--version` are added automatically. Defining `help` or
`version` in the specification replaces the generated one. The version
string is taken from the `version` variable in `envir`, then from
`VERSION`, and a second line reports the versions of R and of the
packages used by argitect (see `argitect_options("version_meta")`).

## Examples

``` r
argitect(
    "count=i", "Number of items.", 
    "verbose!", "Print messages.",
    argv_str = "--count 3 --verbose"
)
count
#> [1] 3
verbose
#> [1] TRUE
```
