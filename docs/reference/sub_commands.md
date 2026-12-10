# Setting sub commands

Dispatches to an external R script based on the first command-line
argument. The remaining command-line arguments are passed to the
selected script.

## Usage

``` r
sub_commands(
  ...,
  help_head = NULL,
  help_foot = NULL,
  argv_str = NULL,
  options = NULL,
  before = NULL,
  after = NULL
)
```

## Arguments

- ...:

  Specification of commands.

- help_head:

  Head of the help message.

- help_foot:

  Foot of the help message.

- argv_str:

  A string containing command-line arguments. Only for testing purposes.

- options:

  Options of the parent script, as a vector of specification/description
  pairs like the specification of [`argitect()`](argitect.md), Only
  scalar options are allowed (`name=s`, `name=i`, `name=f`, `name!`,
  ...).

- before:

  A function of one argument, called with the values of the parent
  options just before the sub-script is run, which is the place to set
  up the environment ([`setwd()`](https://rdrr.io/r/base/getwd.html),
  [`Sys.setenv()`](https://rdrr.io/r/base/Sys.setenv.html),
  [`options()`](https://rdrr.io/r/base/options.html), ...).

- after:

  A function of one argument, called with the values of the parent
  options after the sub-script has finished (also when it fails).

## Value

Invisible `NULL`.

## Details

See vignette "Dispatching to sub-commands" for details.

## Examples

``` r
d = tempfile("argitect_sub_")
dir.create(d)
writeLines(c(
    'library(argitect)',
    'argitect("x=i", "X.")',
    'cat("x =", x, "\n")'
), file.path(d, "cmd1.R"))
writeLines(c(
    'library(argitect)',
    'argitect("y=s", "Y.")',
    'cat("y =", y, "\n")'
), file.path(d, "cmd2.R"))
sub_commands(
    file.path(d, "cmd1.R"), "First command",
    file.path(d, "cmd2.R"), "Second command",
    argv_str = "cmd1 --x 5")
#> x = 5 
```
