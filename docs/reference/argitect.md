# Parse command-line arguments

A pure-R command-line argument parser that reimplements the
functionality of the Perl module `Getopt::Long` without any external
dependency, and additionally supports many new features.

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
  default = list(),
  validate = list(),
  transform = list(),
  deprecated = list()
)
```

## Arguments

- ...:

  Argument specifications. They can be given as
  specification-description pairs, or a single text template.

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

  The width of the help message. A vector of one or two numbers. The
  second number is only used by the two-column style. Defaults to
  `argitect_options("help_width")`.

- value_sep:

  The separator used to split multiple values inside a single
  `name=value` pair for a vector sub-argument. The default `"auto"`
  detects the separator among `","`, `";"`, `":"`, `"|"` and `"/"`
  (whitespace last) by picking the one that satisfies the type and count
  constraints. In a shell, `;`, `|`, and whitespace are metacharacters,
  so a value that uses one of them as the separator has to be quoted,
  e.g. `--arg tag=a,b 'count=1;2;3'`.

- default:

  A named list of default values.

- validate:

  A named list of validator functions, one per argument, used to check
  the validity of a value (allowed values, existing files, mutual
  exclusion, ...). See the vignette **"Validate and transform option
  values"** for details.

- transform:

  A named list of transform functions, one per argument, that reformat a
  parsed value before it is validated and exported (for example a
  wildcard expanded to a file list). See the vignette **"Validate and
  transform option values"** for details.

- deprecated:

  A named list of deprecated option names, in the form
  `list(old = "new")`. Only the new option is declared in the
  specification; the old name shares it. When `old` is given on the
  command line, a warning is emitted and the value is taken as `new`.
  The old name is not shown in the help message and never exported as a
  variable.

## Value

Invisibly, a list of the parsed argument objects. Parsed values are also
exported to `envir` as variables named after the first specification
name.

## Details

See the main vignette "Parsing command-line arguments with argitect" for
more details.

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
