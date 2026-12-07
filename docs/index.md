# argitect ![logo](https://github.com/user-attachments/assets/f57040dd-e8c6-422c-9261-b1482b530d34)

“argitect” is a phonetic approximation of “architect”.

The **argitect** package is a pure-R command-line argument parser that
reimplements the functionality of the Perl module
[**Getopt::Long**](https://perldoc.pl/Getopt::Long) without any external
dependency, while providing a lot of additional features:

1.  Positional arguments.
2.  Rich, customizable help messages.
3.  Argument validation and transformation.
4.  Sub-commands.
5.  Import and export arguments from configuration files or environment
    variables.
6.  Export templates for common workflow frameworks.

## Install

``` r

install.packages("argitect")
```

## Usage

``` r

library(argitect)

cutoff = 0.05
argitect(
    "number=i", "Number of items.",
    "cutoff=f", "Cutoff for filtering results.",
    "verbose!", "Print message.",
    "input=s#", "Input file (positional)."
)
```

Run from the command line:

    ~\> Rscript foo.R --number 4 --cutoff 0.01 --verbose data.txt
    ~\> Rscript foo.R -n4 -c=0.01 --no-verbose data.txt

And the help message is automatically generated:

    ~\> Rscript foo.R --help
    Usage: Rscript foo.R [options] [input]

    Options:
      --number, -n integer
        Number of items.
      --cutoff, -c numeric
        Cutoff for filtering results.
        [default: 0.05]
      --verbose, --no-verbose
        Print message.
        [default: off]
      <input> character
        Input file (positional).
      --help, -h
        Print help message and exit.
      --version
        Print version information and exit.

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

Parsed values are exported as R variables in the calling environment.

## Specification language

A switch takes no value and is written `name[|alias...][marker]`, where
the marker is `!` (or `?`) for a logical switch and `+` for a counting
one. An option that takes a value is written
`name[|alias...][marker]=spec`: the markers belong to the names, so an
optional option is `vcf?=s`. The value part `spec` is an optional
**mode** and an optional **type**, optionally followed by a bracketed
range or sub-argument list.

- modes: `i` integer, `f` numeric, `s` character, `l` logical
- types: `$` scalar (the default), `#` positional, `@` vector, `%` hash
  (list)
- ranges and keys: `{n}` exactly `n` values, `{lo,hi}` between `lo` and
  `hi`, `{lo,}` at least `lo`, `{,hi}` at most `hi`, and `{a,b,c}` a
  fixed set of names (a named vector for `@`, typed sub-arguments for
  `%` and `#`)
- markers, written with the names: `?` optional (the value is `NULL`
  when it is omitted), `+` counting (`-vv` is 2, `--verbose 2` and `-v2`
  are also 2, `-v0` and `--no-verbose` are 0), `!` logical and negatable
  with `--no-verbose`

| Spec                 | Meaning                                         |
|----------------------|-------------------------------------------------|
| `number=i`           | single integer scalar                           |
| `name=s`             | single character scalar                         |
| `length|size=i`      | integer scalar with two option names            |
| `vcf?=s`             | optional character scalar (`NULL` when omitted) |
| `tag=i@`             | integer vector                                  |
| `tag=i@{2,4}`        | integer vector with 2 to 4 elements             |
| `tag=i@{,4}`         | integer vector with at most 4 elements          |
| `tag=i@{3,}`         | integer vector with at least 3 elements         |
| `coord=i@{x,y}`      | integer vector with the fixed names `x` and `y` |
| `param=s%`           | name=value pairs with character values          |
| `arg=i%{foo, bar=f}` | hash with typed sub-arguments                   |
| `input=s#`           | one positional argument                         |
| `files=s#{}`         | one or more positional arguments                |
| `pair=i#{a,b}`       | two positional arguments bound to `a` and `b`   |
| `verbose!`           | logical, negatable with `--no-verbose`          |
| `verbose|v+`         | counting: `-v` is 1, `-vvv` is 3, `-v0` is 0    |

## Sub-commands

``` r

sub_commands(
    "cmd1.R", "First command.",
    "cmd2.R", "Second command."
)
```

Run from the command line:

    Rscript main.R cmd1 ...

## Use of AI

The package was developed with assistance from DeepSeek
(deepseek-v4.1-flash).

## Lisence

MIT @ Zuguang Gu
