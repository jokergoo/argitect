# Parsing command-line arguments with argitect

------------------------------------------------------------------------

**argitect** (a phonetic approximation of “architect”) is a pure-R
command-line argument parser. aims to build architecture of command-line
options. It reimplements the functionality of the Perl module
[**Getopt::Long**](https://metacpan.org/pod/Getopt::Long) without any
external dependency, and additionally supports positional arguments and
flexible help messages.

## A quick example

The following code is normally put to the beginning of an R script:

``` r

library(argitect)

cutoff = 0.05
argitect(
    "number=i", "Number of items.",
    "cutoff=f", "Cutoff for filtering results.",
    "verbose!", "Print messages."
)
```

The script (if the script is called `foo.R`) is then executed with
command-line arguments, for example in one of the following forms:

    ~\> Rscript foo.R --number 4 --cutoff 0.01 --verbose
    ~\> Rscript foo.R --number=4 -cutoff=0.01 --verbose
    ~\> Rscript foo.R -n 4 -c 0.01 -v
    ~\> Rscript foo.R -n4 -c=0.01 -v
    ~\> Rscript foo.R -n=4 --no-verbose

In this example, `number` is a mandatory option and it should only be in
integer mode. `cutoff` is optional and it already has a default value
0.05. `verbose` is a logical option. If parsing is successful, two
variables `number` and `verbose` will be imported into the working
environment with the specified values. Value for `cutoff` will be
updated if it is specified in command-line.

The help message is automatically generated according to the option
specifications.

    ~\> Rscript foo.R --help

    Usage: Rscript foo.R [options]

    Options:
      --number, -n integer
        Number of items. 
      --cutoff, -c numeric
        Cutoff for filtering results.
        [default: 0.05] 
      --verbose, --no-verbose
        Print messages.
        [default: off] 
      --help, -h
        Print help message and exit. 
      --version
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

## Specification

Each specifier of command-line options consists of two parts: the name
specification and the option specification.

    length|size|l=i@{}

Here `length|size|l` is a list of option names separated by `|`, where
`length` is the main option name, and others are aliases. The remaining
part (`i@{}`) is the option specification which defines the data mode,
the storage type, and the range of the arguments.

    [option name|alias name...]=[mode][type][constraint]

### The option name

In a specification, there is a main option name. Multiple alias names
are allowed. The main argument name must only contain letters, numbers,
characters of `_` or `.` (but cannot start with `_`). It must be a valid
R object name. There is no naming restriction for alias names. In the
following example:

    length|size=i

It can be specified as one of

    ~\> Rscript foo.R --length 12
    ~\> Rscript foo.R --size 12

both pointing to the `length` option. When partial matching from the
first character is unique, users can provide a part of the option name.

    ~\> Rscript foo.R --len 12
    ~\> Rscript foo.R --si 12

It does not matter whether the command-line argument is specified by
`--` or `-`, or the value is specified by a space or `=`.

    ~\> Rscript foo.R --length=12
    ~\> Rscript foo.R -length=12
    ~\> Rscript foo.R -len=12
    ~\> Rscript foo.R --size=12

If the first letter of the option name is unique, it can be used as a
single-letter flag.

    ~\> Rscript foo.R -l 12
    ~\> Rscript foo.R -l=12
    ~\> Rscript foo.R -l12

Since the main option name does not allow the character of `"-"`, for
multi-word option names, underline can be used to connect words while in
the command-line interface, hyphen can be used instead. For example, for
the following specification,

    min_length_of_word=i

then under command-line, this option can be set via:

    ~\> Rscript foo.R --min-length-of-word 10

Of cource `--min_length_of_word 10` also works.

### Data mode

Four data modes are supported, which are logical, integer, numeric and
character, encoded by a single-letter:

- `l`, logical,
- `i`, integer,
- `f`, numeric,
- `s`, character.

For the logical mode, `verbose=l` is the same as `verbose!`. The
configuration of logical options will be introduced in Section “Logical
argument”.

In particular, for the integer mode, besides providing a normal decimal
integer as the option value under the command-line, integers can also be
in the binary, octal, and hexadecimal forms.

    num=i

    ~\> Rscript foo.R --num 20
    ~\> Rscript foo.R --num 0b10100
    ~\> Rscript foo.R --num 0o24     # or --num 024
    ~\> Rscript foo.R --num 0x14

### Where do the arguments go

Options with values from command-line arguments will be imported into an
environment as R variables. By default it is the environment where
[`argitect()`](../reference/argitect.md) is called. The first name in
the option name specification is taken as the corresponding variable
name. That is why we require the first option name to be a valid R
object. If the R variable is already defined with a proper value, the
corresponding option will have default value, and is then called an
optional option that not mandatory to be specified on the command-line.

``` r

cutoff = 0.05
argitect(
    "number=i", "Number of items.",
    "cutoff=f", "Cutoff for filtering results.",
    "verbose!", "Print message."
)

print(number)
print(cutoff)
print(verbose)
```

In this example, `cutoff` already has a default value `0.05`, then it is
optional on the command-line.

    ~\> Rscript foo.R --number 2 --verbose

    [1] 2
    [1] 0.05
    [1] TRUE

Note the format of the default value of an option should be compatible
to the corresponding specification. We will introduce it in later
sections.

### Logical argument

A logical option always has a default value of `FALSE` if it is not
created in advance.

``` r

argitect(
    "verbose!", "Print message."
)
```

    Usage: Rscript foo.R [options]

    Options:
      --verbose, --no-verbose
        Print message.
        [default: off] 
      --help, -h
        Print help message and exit. 
      --version
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

`"verbose!"` and `"verbose=l"` are identical. A default value can also
be set for logical option.

``` r

verbose = TRUE
argitect(
    "verbose!", "Print message."
)
```

    Usage: Rscript foo.R [options]

    Options:
      --verbose, --no-verbose
        Print message.
        [default: on] 
      --help, -h
        Print help message and exit. 
      --version
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

The negation of a logical option can be specified as one of:

    ~\> Rscript foo.R --no-verbose
    ~\> Rscript foo.R --not-verbose

If a single letter flag is available for each logical option, they can
be bundled to specify.

``` r

argitect(
    "close!",  "Close the connection.",
    "delete!", "Delete the file.",
    "exit!",   "Exit the script."
)
```

    Usage: Rscript foo.R [options]

    Options:
      --close, -c, --no-close
        Close the connection.
        [default: off] 
      --delete, -d, --no-delete
        Delete the file.
        [default: off] 
      --exit, -e, --no-exit
        Exit the script.
        [default: off] 
      --help, -h
        Print help message and exit. 
      --version, -v
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

    ~\> Rscript foo.R -cde
    ~\> Rscript foo.R -cd -e

Or manually set a single-letter name for each logical option:

``` r

argitect(
    "close |a!",  "Close the connection.",
    "delete|b!",  "Delete the file.",
    "exit  |c!",  "Exit the script."
)
```

    Usage: Rscript foo.R [options]

    Options:
      --close, -a, --no-close
        Close the connection.
        [default: off] 
      --delete, -b, -d, --no-delete
        Delete the file.
        [default: off] 
      --exit, -c, -e, --no-exit
        Exit the script.
        [default: off] 
      --help, -h
        Print help message and exit. 
      --version, -v
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

    ~\> Rscript foo.R -abc

If there is already an option `abc=i`, then `-abc` has the priority to
match the `abc` option.

### Data storage type

There are three storage type of option values: a single scalar element,
a vector-like object and an object of name-value pairs. Each structure
has a special mark symbol to represent.

#### Scalar

The symbol for the scalar data structure is `$`, however, it can be
ommited because it is the default symbol if not specified.

    size=i$
    size=i

Logical options also correspond to logical scalars, the specification is
one of:

    verbose=l
    verbose!

A bare symbol of positinoal argument also returns a scalar.

    pos=i#

If an option has a default value, the data mode and structure should be
compatible with the corresponding specification.

#### Vector

Technically, in R, a scalar is a vector of length 1. However, here we
discriminate these two scenarios. The symbol for vector/array is `@`,
where a set of values can be specified after the option name.

``` r

argitect(
    "size=i@", "Size of a cubic."
)
```

    ~\> Rscript foo.R --size 1 2 3

A positional option explicitely with
[`{}`](https://rdrr.io/r/base/Paren.html) also accepts a set of values.

``` r

argitect(
    "rgb=i#{}", "RGB channels."
)
```

    ~\> Rscript foo.R 255 10 10

`size=i@` and `size=i@{}` are identical.
[`{}`](https://rdrr.io/r/base/Paren.html) is used to put constraints
inside, which will be introduced in the next section.

#### Hash/List

It is not proper to call it a hash since the option is stored as an R
list structure while not a hash. However, the **argitect** package is
developed based on the Perl module **Getopt:Long** where `%` is the
symbol for hash. So here we still call it a hash to emphasize it
contains name-value pairs.

The symbol for hash is `%`, where a list of name-value pairs are
specified after the option name.

``` r

argitect(
    "size=i%", "size"
)
```

    ~\> Rscript foo.R --size a=1 b=2 c=3

`size=i%` and `size=i%{}` are identical.

### Option constraint

For the options in the structure of vectors and hashes, the amount of
elements can be further controlled.

The number of values for `size` is between 2 and 4:

``` r

argitect(
    "size=i@{2,4}", "size"
)
```

The number of values for `size` does not exceed 3:

    ~\> Rscript foo.R --size 1 2 3

``` r

argitect(
    "size=i@{,3}", "size"
)
```

    ~\> Rscript foo.R --size 1
    ~\> Rscript foo.R --size 1 2 
    ~\> Rscript foo.R --size 1 2 3 

The number of values for `size` is at least 3:

``` r

argitect(
    "size=i@{3,}", "size"
)
```

    ~\> Rscript foo.R --size 1 2 3 
    ~\> Rscript foo.R --size 1 2 3 4

A set of names can be set in [`{}`](https://rdrr.io/r/base/Paren.html),
then the option will be a named vector. In the next example, `size` can
only accept two elements.

``` r

argitect(
    "size=i@{foo,bar}", "size"
)
```

    ~\> Rscript foo.R --size foo=1 bar=2

Then on the R environment, the value of `size` is
`c(foo = 1L, bar = 2L)`.

Adding a tailing comma allows more self-defined names besides those
having been provided.

``` r

argitect(
    "size=i@{foo,bar,}", "size"
)
```

    ~\> Rscript foo.R --size foo=1 bar=2 abs=3 xyz=4

Similarly for hash, the following example only allows two elements for
`size`.

``` r

argitect(
    "size=i%{foo,bar}", "size"
)
```

    ~\> Rscript foo.R --size foo=1 bar=2

The command-line usages is the same as `i@{foo,bar}`, but here `size`
has the value of `list(foo = 1L, bar = 2L)`.

Adding a tailing comma also allows more self-defined names.

``` r

argitect(
    "size=i%{foo,bar,}", "size"
)
```

    ~\> Rscript foo.R --size foo=1 bar=2 abs=3 xyz=4

Being different from vectors, elements in a hash (or a list) can be in
different modes. The the data mode can be defined as `i%` which globally
controls the data mode of all its elements. Also data mode can be set
for individual elements.

In the next example, the global mode is integer `i`, sub-argument `foo`
has its own mode `f` and `bar` inherits the global one.

``` r

argitect(
    "size=i%{foo=f,bar}", "size"
)
```

    ~\> Rscript foo.R --size foo=1.5 bar=2

If the data mode is not specified on the global level, then every
individual sub-argument should explicitely specify its data mode.

``` r

argitect(
    "size=%{foo=f,bar=i}", "size"
)
```

    ~\> Rscript foo.R --size foo=1.5 bar=2

Besides sub-argument as scalars, they can also be vectors. In the next
example, sub-argument `foo` expects a set of integers. For the list of
values assign to a sub-argument, elements should be separated by one of
`","`, `";"`, `":"`, `"|"` and `"/"` without spaces.

``` r

argitect(
    "size=%{foo=i@,bar=f}", "size"
)
```

    ~\> Rscript foo.R --size foo=1,2,3,4 bar=1.5

Similarly, constraints of sub-argument can be set as follows, but
constraints as a set of names are not allowed for sub-arguments (only
allows numeric constraints).

``` r

argitect(
    "size=%{foo=i@{2,3},bar=s@{1,2}}", "size"
)
```

Sub-argument allows alias names. There is no restriction of how to name
them.

``` r

argitect(
    "size=i%{foo|bar|xyz", "size"
)
```

    ~\> Rscript foo.R --size foo=1
    ~\> Rscript foo.R --size bar=1
    ~\> Rscript foo.R --size xyz=1

On the R side, the value of `size` is always `list(foo = 1L)`.

For positional options, one (e.g. `{3}`, `{3,}`, `{,3}`) or two numbers
(`{2,4}`) can be used to specify the ranges of the number of values.

``` r

argitect(
    "size=i#{3}", "size"
)
```

    ~\> Rscript foo.R --size 1 2 3

In the positional option specification, names are also allowed.

``` r

argitect(
    "rgb=i#{red, green, blue}", "RGB channels."
)
```

    ~\> Rscript foo.R 255 128 128

In above example, `rgb` is stored as
`c(red = 255L, green = 128L, blue = 128L)`. Note positional option does
not allow tailing comma.

Positional options can also be put as sub-arguments. Following are
examples:

``` r

argitect(
    "size=%{foo=i#, bar=s}", "size"
)
```

    ~\> Rscript foo.R --size 1 bar=a

``` r

argitect(
    "size=%{foo=i#{2}, bar=s@}", "size"
)
```

    ~\> Rscript foo.R --size 1 2 bar=a,b,c
    ~\> Rscript foo.R --size 1,2 bar=a,b,c
    ~\> Rscript foo.R --size foo=1,2 bar=a,b,c

``` r

argitect(
    "size=%{foo=i#{2}, bar=s#{}}", "size"
)
```

    ~\> Rscript foo.R --size 1 2 a b c
    ~\> Rscript foo.R --size 1,2 a,b,c
    ~\> Rscript foo.R --size foo=1,2 bar=a,b,c

``` r

argitect(
    "size=%{foo=i#{2}, bar=i#{3}}", "size"
)
```

    ~\> Rscript foo.R --size 1 2 4 5 6
    ~\> Rscript foo.R --size 1,2 4,5,6

Then `size` has the value `list(foo = 1:2, bar = 4:5)`.

### Positional options

Positional options can be put as the first few options or the last few
options in the specification.

``` r

argitect(
    "size=i", "Size.",
    "cutoff=f", "Cutoff.",
    "file=s#", "File"
)
```

    ~\> Rscript foo.R --size 10 --cutoff 0.01 input.txt

Or

``` r
argitect(
    "file=s#", "File"，
    "size=i", "Size.",
    "cutoff=f", "Cutoff."
)
```

    ~\> Rscript foo.R input.txt --size 10 --cutoff 0.01 

## Other ways to receive arguments

Vignette [“Import and export directives”](directive.md) provides more
details on this topic.

### From a configutation file

All command-line arguments can be put into a configuration file and set
it as the only argument for the script. Two configuration formats are
supported: the json format and the yaml format. The configuration is
specified in the following ways. `@import` is identical to
`@import_json`.

    Rscript foo.R @import_json=conf.json
    Rscript foo.R @import_yaml=conf.yaml

For the following example:

``` r

argitect(
    "number=i", "Number.",
    "cutoff=f", "Cutoff.",
    "verbose!", "Verbose.",
    "tag=@s",   "Tags"
)
```

The json configuration file:

``` js
{ "number": 5, "cutoff": 0.01, "verbose": true, "tag": ["a", "b"] }
```

The json formats for various data type are:

    arg=i          {"arg": 1}
    arg=i@         {"arg": [1, 2, 3]}
    arg=i@{x, y}   {"arg": {"x": 1, "y": 2}}
    arg=i%         {"arg": {"x": 1, "y": 2}}
    arg={x=i@}     {"arg": {"x": "1,2"}} or {"arg": {"x": [1, 2]}}
    arg=i#{}       {"arg": [1, 2, 3]}
    verbose!       {"verbose", true}

And the yaml configuration file looks like:

``` yaml
number: 7
cutoff: 0.5
verbose: false
tag: [x, yy, z]
```

The yaml formats are:

    arg=i          arg: 1
    arg=i@         arg: [1, 2]
    arg=i@{x, y}   arg: {"x": 1, "y": 2}
    arg=i%         arg: {"x": 1, "y": 2}
    arg={x=i@}     arg: {"x": [1, 2]}
    arg=i#{}       arg: [1, 2, 3]
    verbose!       verbose: true

For vector and hash, they can also be written in the block style:

``` yaml
arg:
  - 1
  - 2
```

``` yaml
arg:
  x: 1
  y: 2
```

``` yaml
arg:
  x: [1, 2]
```

`-` and `stdin` in `@import_*` directives can be used for configuration
file, meaning configurations are read from standard input.

### From environmental variables

For some workflow development, command-line arguments are preferred to
be provided as environmental variables. The `@env` directive can be
turned on and options can be specified by using `ARGITECT_` (by default)
as the prefix.

    ~\> export ARGITECT_NUMBER=1 ARGITECT_CUTOFF=0.01 ARGITECT_VERBOSE=true ARGITECT_TAG=a,b,c
    ~\> Rscript foo.R @env

Then arguments will be looked up in the environmental tables.

## Session info

``` r

sessionInfo()
```

    R version 4.6.0 (2026-04-24)
    Platform: aarch64-apple-darwin23
    Running under: macOS 27.2.1

    Matrix products: default
    BLAS:   /Library/Frameworks/R.framework/Versions/4.6/Resources/lib/libRblas.0.dylib 
    LAPACK: /Library/Frameworks/R.framework/Versions/4.6/Resources/lib/libRlapack.dylib;  LAPACK version 3.12.1

    locale:
    [1] en_GB.UTF-8/en_GB.UTF-8/en_GB.UTF-8/C/en_GB.UTF-8/en_GB.UTF-8

    time zone: Asia/Shanghai
    tzcode source: internal

    attached base packages:
    [1] stats     graphics  grDevices utils     datasets  methods   base     

    other attached packages:
    [1] argitect_0.2.0 knitr_1.52    

    loaded via a namespace (and not attached):
     [1] digest_0.6.39       desc_1.4.3          R6_2.6.1           
     [4] GlobalOptions_0.1.4 fastmap_1.2.0       xfun_0.62          
     [7] cachem_1.1.0        htmltools_0.5.9     rmarkdown_2.32     
    [10] lifecycle_1.0.5     cli_3.6.6           sass_0.4.10        
    [13] pkgdown_2.2.1       textshaping_1.0.5   jquerylib_0.1.4    
    [16] systemfonts_1.3.2   compiler_4.6.0      tools_4.6.0        
    [19] ragg_1.5.2          bslib_0.12.0        evaluate_1.0.5     
    [22] yaml_2.3.12         otel_0.3.0          jsonlite_2.0.0     
    [25] rlang_1.3.0         fs_2.1.0            htmlwidgets_1.6.4  
