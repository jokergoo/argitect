# argitect  <img width="300" alt="logo" src="https://github.com/user-attachments/assets/f57040dd-e8c6-422c-9261-b1482b530d34" align="right" />

[![CRAN](https://www.r-pkg.org/badges/version/argitect)](https://cran.r-project.org/web/packages/argitect/index.html)
[![CRAN](https://cranlogs.r-pkg.org/badges/grand-total/argitect)](https://cran.r-project.org/web/packages/argitect/index.html)
[![R-CMD-check](https://github.com/jokergoo/argitect/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/jokergoo/argitect/actions/workflows/R-CMD-check.yaml)


"argitect" is a phonetic approximation of "architect".


The **argitect** package is a pure-R command-line argument parser that reimplements the functionality of
the Perl module [**Getopt::Long**](https://perldoc.pl/Getopt::Long) without any
external dependency, while providing a lot of additional features:

1. Positional arguments. 
2. Rich, customizable help messages. 
3. Argument validation and transformation.
4. Sub-commands.
5. Import and export arguments from configuration files or environment variables.
6. Export templates for common workflow frameworks.


## Install

```r
install.packages("argitect")
```

## Usage

```r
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

```
~\> Rscript foo.R --number 4 --cutoff 0.01 --verbose data.txt
~\> Rscript foo.R -n4 -c=0.01 --no-verbose data.txt
```

And the help message is automatically generated:

```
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
```

Parsed values are exported as R variables in the calling environment.


## Sub-commands

```r
sub_commands(
    "cmd1.R", "First command.",
    "cmd2.R", "Second command."
)
```

Run from the command-line:

```
Rscript main.R cmd1 ...
```

## Use of AI

The package was developed with assistance from DeepSeek (deepseek-v4.1-flash).

## Lisence

MIT @ Zuguang Gu

