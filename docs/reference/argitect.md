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
  validate = list(),
  transform = list(),
  deprecated = list()
)
```

## Arguments

- ...:

  Argument specifications. They can be given as
  specification-description pairs, or a single text template. See
  Details and vignettes.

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

There are two kinds of arguments. A *switch* takes no value and is
declared by its names followed by a marker: `!` makes it a logical
switch (negatable with `--no-verbose`), `?` is the same as `!`, and `+`
makes it a counting switch (`-vvv` gives 3, `--no-verbose` resets it to
0). An option that takes a value is declared as `names?mode[type]`: the
markers `!`, `?` and `+` are written with the names, on the left of the
value part, so `?` makes the option optional and `+` makes it counting.
The value part consists of an optional *mode* (`i` integer, `f` numeric,
`s` character, `l` logical) and an optional *type* (`$` scalar, `#`
positional, `@` vector, `%` hash), optionally followed by a bracketed
range or sub-argument list. The `i` mode also accepts extended integer
notation: `0x`/`0X` hexadecimal, `0b`/`0B` binary, `0`/`0o`/`0O` octal
(e.g. `0123`), and decimal. Both numeric modes (`i` and `f`) accept
`Inf` and `-Inf` (in any case) as an unbounded limit; such a value is
stored as a double, so e.g. a maximum count can be set to `Inf` while
other values stay integers. A token such as `-Inf` is read as a value
where a value is expected, i.e. after an option that takes a value or
for a positional argument with a numeric mode, so `--x -Inf` and
`--tag a -Inf` give the value `-Inf`; at the position of a new option it
is an option name, or a bundle of one-letter names such as `-I -n -f`,
so a bare `-Inf` is reported as an unknown option.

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

- `"verbose|v+"`: a counting option, `-vvv` gives 3.

- `"vcf?=s"`: an optional character scalar.

If a variable with the first name already exists in `envir` (and is not
a function), it is used as the default value and the option becomes
optional; the value is type checked against the specification. This
looks at the R calling environment (the `envir` argument), not at the
operating-system environment variables, which are only read when the
`@env` directive is given. The `?` marker only says that the option does
not have to be given: an existing variable is still used as the default,
and when there is neither a variable nor a value on the command line the
variable is `NULL`. Logical options always default to `FALSE` if it is
not pre-set.

### help and version

`--help` and `--version` are added automatically. Defining `help` or
`version` in the specification replaces the generated one. `--version`
prints the version of the script (the `version` variable in `envir`,
then `VERSION`) followed by the version of R it runs on.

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
