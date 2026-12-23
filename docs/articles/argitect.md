# Parsing command-line arguments with argitect

**argitect** (a phonetic approximation of “architect”) is a pure-R
command-line argument parser. It aims to build architecture for
command-line options. It reimplements the functionality of the Perl
module [**Getopt::Long**](https://metacpan.org/pod/Getopt::Long) without
any external dependency, and additionally supports positional arguments,
flexible help messages and many more new features.

## A quick example

The following code is normally put to the beginning of an R script:

``` r

library(argitect)

cutoff = 0.05
argitect(
    "number=i",   "Number of items.",
    "cutoff=f",   "Cutoff for filtering results.",
    "verbose|v!", "Print messages."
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
0.05. `verbose` is a logical option with an alias name `v`. If parsing
is successful, two variables `number` and `verbose` will be exported to
the working environment with the specified values. Value for `cutoff`
will be updated if it is specified in command-line.

The help message is automatically generated according to the option
specifications.

    ~\> Rscript foo.R --help

    Usage: Rscript foo.R [options]

    To avoid loading user and site profiles, run with `Rscript --vanilla foo.R`.
    Options:
      --number, -n integer
        Number of items. 
      --cutoff, -c numeric
        Cutoff for filtering results.
        [default: 0.05] 
      --verbose, -v, --no-verbose
        Print messages.
        [default: off] 
      --help, -h
        Print help message and exit. 
      --version
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

This vignette mainly introduces the syntax of command-line option
specifications. There are the other vignettes in this package:

1.  [Customizing help messages](help.md)
2.  [Validate and transform option values](validate.md)
3.  [Import, export and template directives](directive.md)
4.  [Dispatching to sub-commands](sub_commands.md)
5.  [Reading from standard input](pipe.md)

## Specification

There are mainly two types of specifications where one only needs option
names to be specified (e.g. `--option`), and the other needs values
after the option names in the command-line (e.g. `--option value`).

### Logical and counting options

Logical and counting options only accept option names to be specified
from the command-line. The format of the specification is:

    name[|alias...][marker]

In this format, there must be a main option name and optionally several
alias names separated by `|`. Then a marker symbol indicating whether
the option is a logical option or a counting option. A typical option is
`verbose` which normally controls whether to print messages.

In the next example, values on the even-numbered positions are the
description of the corresponding options, which we will introduce
in-depth in vignette [“Customizing help messages”](help.md). In this
vignette, we only focus on the values on odd-numbered positions in
[`argitect()`](../reference/argitect.md).

#### Logical options

A logical option has the marker `!`:

``` r

argitect(
    "verbose!", "Print messages."
)
```

Then from command-line,

    ~\> Rscript foo.R --help

    Usage: Rscript foo.R [options]

    To avoid loading user and site profiles, run with `Rscript --vanilla foo.R`.
    Options:
      --verbose, --no-verbose
        Print messages.
        [default: off] 
      --help, -h
        Print help message and exit. 
      --version
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

There are several ways to specify `verbose` option. They are all
identical:

    ~\> Rscript foo.R --verbose
    ~\> Rscript foo.R --no-verbose
    ~\> Rscript foo.R --not-verbose
    ~\> Rscript foo.R -verbose
    ~\> Rscript foo.R --!verbose
    ~\> Rscript foo.R --verbose=TRUE

As will be explained more in the remaining part of this vignette, the
first letter of the option name will be automatically added as a flag if
it is unique across all options. There are always two reserved options
`--help` and `--version`. So for `verbose`, the single-letter `v` cannot
be automatically added because it has conflict to `version`, but we can
explicitely assign `v` to `verbose` by adding it as an alias name of
`verbose`.

``` r

argitect(
    "verbose|v!", "Print messages."
)
```

In this case, `v` links to `verbose`, and from command-line, there are
more types of specifications of `verbose`:

    ~\> Rscript foo.R -v
    ~\> Rscript foo.R --no-v
    ~\> Rscript foo.R -no-v
    ~\> Rscript foo.R -!v

After the command-line arguments are successfully parsed, an R variable
with the same name `verbose` will be exported to the calling
environment, which is, in most cases, the global environment of the R
script.

``` r

argitect(
    "verbose|v!", "Print messages."
)
cat("verbose =", verbose, "\n")
```

    ~\> Rscript foo.R --verbose

    verbose = TRUE 

    ~\> Rscript foo.R --no-verbose

    verbose = FALSE 

When there are multiple logical options and all of them have
single-letter flags, the flags can be bundled specified.

``` r

argitect(
    "arg1|a", "Arg1.",
    "arg2|b", "Arg2.",
    "arg3|c", "Arg3.",
)
```

    ~\> Rscript foo.R -abc  # same as -a -b -c

Note if there is an option called `abc`, then the `abs` option has
priority to match `-abc`.

The logical option is by default always `FALSE` unless it has an
explicite default value.

For compatibility, there are also several other identical ways to
specify logical options: `verbose|v`, `verbose|v?`, `verbose|v=l`, but
they are only for internal compatibility and not suggested to use.

#### Counting options

The counting option has the marker `+`. Multiple specifications of the
option incrementally add or remove the count of the option. In the next
exmaple, setting `verbose` with `+` can be used to control the level of
verbosity of printing messages.

``` r

argitect(
    "verbose|v+", "Levels of verbosity."
)
cat("verbose =", verbose, "\n")
```

There are several ways to specify values for the counting option from
command-line.

    ~\> Rscript foo.R --verbose --verbose --verbose      # verbose will be 3
    ~\> Rscript foo.R --verbose --verbose --no-verbose   # verbose will be 1

In the R environment, the corresponding counting variable `verbose` is
an integer scalar starting always from 0. Adding 1 if `--verbose` or its
aliases is specified, and substracting 1 if `--no-verbose` or its
aliases, with minimal value to 0.

If the single-letter flag is available, it can be bundled or simply with
an integer representing the number of flags.

    ~\> Rscript foo.R -v -v -v      # verbose will be 3
    ~\> Rscript foo.R -vvv          # verbose will be 3
    ~\> Rscript foo.R -v3           # verbose will be 3

Last, for compatibility, since the variable `verbose` is stored as an
integer, an integer value can be directly set on the command-line.

    ~\> Rscript foo.R --verbose=3      # verbose will be 3
    ~\> Rscript foo.R --verbose 3      # verbose will be 3
    ~\> Rscript foo.R -v=3             # verbose will be 3
    ~\> Rscript foo.R -v 3             # verbose will be 3

`verbose|v+=i`, `verbose|v=i+` (the symbol `i` will be introduced in the
next section) is identical to `verbose|v+`, but only for internal
compatibility and not suggested to use.

Following table summarizes the markers of logical and couting variables.

| Marker | Meaning            |
|--------|--------------------|
| `!`    | logical, negatable |
| `?`    | the same as `!`    |
| `+`    | counting           |

### Name-value options

Not oly supporting a single scalar as the option value,
[`argitect()`](../reference/argitect.md) also allows more complex forms
of values that can be specified on the command-line. The format of the
specification is:

    name[|alias...][marker]=[mode][type][range]

#### Data mode

We start from `[mode]`. In total, four data modes are supported, which
are logical, integer, numeric and character, encoded by a single-letter:

- `l`, logical,
- `i`, integer,
- `f`, numeric,
- `s`, character.

For the logical mode, `verbose=l` is identical to `verbose!`. The `l`
mode is only for internal compatibility. A typical example is as
follows:

``` r

argitect(
    "num=i",    "Numbers.",
    "cutoff=f", "Cutoff.",
    "gender=s", "Gender."
)
cat("num =", num, "\n")
cat("cutoff =", cutoff, "\n")
cat("gender =", gender, "\n")
```

    ~\> Rscript foo.R --help

    Usage: Rscript foo.R [options]

    To avoid loading user and site profiles, run with `Rscript --vanilla foo.R`.
    Options:
      --num, -n integer
        Numbers. 
      --cutoff, -c numeric
        Cutoff. 
      --gender, -g character
        Gender. 
      --help, -h
        Print help message and exit. 
      --version, -v
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

    ~\> Rscript foo.R --num 10 --cutoff 0.05 --gender male

Specifying a wrong data mode for the option from command-line throws an
error.

    ~\> Rscript foo.R --num 0.1 --cutoff 0.05 --gender male

    Error:
    ! Value '0.1' is not a valid integer for option 'num'.

Besides the standard `--option value` form, the specification can be
more flexible on the command-line. The option names also allows partial
match if it is unique.

    ~\> Rscript foo.R --num=10 -cut 0.05 -gend=male

In the previous example, the three options `num`, `cutoff` and `gender`
all have unique single-letter flags. Then values can be specified with
the single-letter flag in the following forms (adding a space, using `=`
or directly after the flag):

    ~\> Rscript foo.R -n10 -c 0.05 -g=male

Note if there is also an option called `n10`, then `n10` has higher
priority to match `-n10`.

In particular, for the integer mode, besides providing a normal decimal
integer as the option value under the command-line, integers can also be
in the binary, octal, and hexadecimal forms.

    num=i

    ~\> Rscript foo.R --num 20
    ~\> Rscript foo.R --num 0b10100
    ~\> Rscript foo.R --num 0o24     # or --num 024
    ~\> Rscript foo.R --num 0x14

#### Data type

In the previous section, we demonstrated option values as a single
scalars. The second part in the specification format `[type]` allows
more types of options values, e.g., a vector and name-value pairs.

The `@` type allows a vector of values.

``` r

argitect(
    "num=i@", "Multiple numbers."
)
cat("num =", num, "\n")
```

    ~\> Rscript foo.R --num 1 2 3

    num = 1 2 3 

There are also other identical ways to specify a vector of values.

    ~\> Rscript foo.R --num 1 --num 2 --num 3
    ~\> Rscript foo.R -n 1 -n 2 -n 3 

In particular, for a continous vector of integers, the values can be
specified as a range. Both increasing and decreasing orders are allowed.
The range can be specified in the form of `a-b`, `a:b`, `a..b` (at least
two dots), or `"a - b"` (the value should be quoted if there are spaces
around `-`)

    ~\> Rscript foo.R --num 1-3
    ~\> Rscript foo.R --num 1:3
    ~\> Rscript foo.R --num 1..3
    ~\> Rscript foo.R --num "1 - 3"
    ~\> Rscript foo.R --num 1-3 6 10..8

When the range includes negative values:

    ~\> Rscript foo.R --num -1-3         # form -1 to 3
    ~\> Rscript foo.R --num -1..-3       # form -1 to 3
    ~\> Rscript foo.R --num -1:-3        # form -1 to 3
    ~\> Rscript foo.R --num "-1 - 3"     # form -1 to 3
    ~\> Rscript foo.R --num -3--1        # form -3 to -1
    ~\> Rscript foo.R --num -3..-1       # form -3 to -1
    ~\> Rscript foo.R --num "-3 - -1"    # form -3 to -1

`Inf` and `-Inf` are allowed

    ~/> Rscript foo.R --num Inf
    ~/> Rscript foo.R --num -Inf

Whether `-Inf` is a value or an option name is automatically detected
based on context.

The `%` type allows a list of key-value pairs.

``` r

argitect(
    "num=i%", "Multiple numbers, require key-value pairs."
)
print(num)
```

    ~\> Rscript foo.R --num a=1 b=2

    $a
    [1] 1

    $b
    [1] 2

The option name can be specified multiple times.

    ~\> Rscript foo.R --num a=1 --num b=2

The `%` type returns an R object as a list. Since the basic design of
**argitect** is based on the Perl module **Getopt:Long** where `%` is a
symbol for hash, we may also say that in the R package, `%` also
correspond to a hash although from the R side, it is not a real hash
object.

In the example, only specifying `i%` is not the typical use because each
key-value pair requires a single scalar in the same mode. In this
example, all should be integer scalars. In Section
[“Sub-options”](#sub-options), we will introduce how to set elements in
different modes for `%` type.

#### Positional options

Symbol `#` indicates positional options, which do not require option
name to be explicitely specified.

``` r

argitect(
    "file=s#", "Path of the file.",
    "num=i",    "Numbers.",
    "gender=s", "Gender."
)
cat("file =", file, "\n")
cat("num =", num, "\n")
cat("gender =", gender, "\n")
```

    ~/> Rscript foo.R input.txt --num 10 --gender male

    file = input.txt 
    num = 10 
    gender = male 

It can be put at any position in the option list.

``` r

argitect(
    "num=i",    "Numbers.",
    "gender=s", "Gender.",
    "file=s#", "Path of the file."
)
```

    ~/> Rscript foo.R --num 10 --gender male input.txt 

`#{}` is almost the same as `@{}` which accepts a vector of values,
except that `#{}` does not necessarily need a option name on the
command-line.

``` r

argitect(
    "files=s#{}", "Path of the files."
)
cat("file =", file, "\n")
```

    ~/> Rscript foo.R a.txt b.txt c.txt

If there are multiple positional options, the partitioning is
automatically done by checking the number of values and their data
modes.

``` r

argitect(
    "rgb=i#{3}", "RGB",
    "files=s#{}", "Path of the files."
)
cat("rgb =", rgb, "\n")
cat("files =", files, "\n")
```

    ~/> Rscript foo.R 255 0 0 a.txt b.txt

    rgb = 255 0 0 
    files = a.txt b.txt 

When a positional option with a variable number of values (`#{}`) is
followed by one with a fixed number (`#` or `#{2}`), enough tokens are
always kept back for the later one, so a variadic positional does not
swallow the value of the positional that comes after it.

``` r

argitect(
    "rgb=i#{}", "RGB of the colour.",
    "file=s#",  "Path of the file."
)
cat("rgb =", rgb, "\n")
cat("file =", file, "\n")
```

    ~/> Rscript foo.R 255 0 0 input.txt

    rgb = 255 0 0 
    file = input.txt 

Last, `#{}` can be used in the same way as `@{}` by providing the option
name. This functionality is mainly used when command-line arguments are
provides in a configuration file or via environment variables, explained
in vignette [“Import, export and template directives”](directive.md).

    ~/> Rscript foo.R --rgb  255 0 0 --files a.txt b.txt

#### Ranges

The third part `[range]` in the specification format controls the number
or the set of the values for the option.

For vectors `@`, the range can be an interval.

``` r

argitect(
    "num1=i@{2,4}", "",  # minimal 2, maximal 4
    "num2=i@{,4}",  "",  # maximal 4
    "num3=i@{2,}",  "",  # minimal 2
    "num4=i@{2}",   "",  # exactly 2
    "num5=i@{}",    "",  # identical to i@
)
```

The range settings of `#{}` is the same as `@{}`.

``` r

argitect(
    "num1=i#{2,4}", "",
    "num2=i#{,4}",  "",
    "num3=i#{2,}",  "",
    "num4=i#{2}",   "",
    "num5=i#{}",    "",
)
```

In R, the elements in a vector can have names. Then, for `@{}`, a list
of names can be provided as names of keys.

`@{}` allows to set a fixed full set of names, a partial fixed set of
names and alias names

``` r

argitect(
    "num1=i@{a,b}",  "",  # exactly two elements
    "num2=i@{a,b,}", "",  # at least two elements
    "num3=i@{a|b}",  ""   # b links to a
)
cat("=== num1 ===\n")
print(num1)
cat("=== num2 ===\n")
print(num2)
cat("=== num3 ===\n")
print(num3)
```

On the command-line, values should be specified as “key=value” pairs.

    ~/> Rscript foo.R --num1 a=1 b=2 --num2 a=3 b=4 c=5 --num3 b=6

    === num1 ===
    a b 
    1 2 
    === num2 ===
    a b c 
    3 4 5 
    === num3 ===
    a 
    6 

Positional options also allows a set of names, but is more strict than
`@{}` that it only allows exact set of allowed names.

``` r

argitect(
    "num1=i#{a,b}", ""
)
print(num1)
```

From the command-line, you will not see difference from requiring no
keys since they are not necessarily to be specified for positional
options, but the corresponding R vector has names.

    ~/> Rscript foo.R --num1 1 2

    a b 
    1 2 

The setting of `%{}` is the same as `@{}`. As has been explained, `i%{}`
is not the major way because it requires all its element are scalars in
the same mode, but this is the base form of [sub-options](#sub-options).

``` r

argitect(
    "num1=i%{a,b}",  "",
    "num2=i%{a,b,}", "",
    "num3=i%{a|b}",  ""
)
```

#### Marker

There is only one marker for the name-value options. The `?` marker
indicates whether the option is optional.

In the following example, `arg2` is optional. If it is not specified
from command-line, it has a default value of `NULL`.

``` r

argitect(
    "arg1=i", "",
    "arg2?=i", ""
)
cat("arg1 =", arg1, "\n")
cat("arg2 =", arg2, "\n")
```

    ~/> Rscript foo.R --arg1 1 --arg2 2

    arg1 = 1 
    arg2 = 2 

    ~/> Rscript foo.R --arg1 1

    arg1 = 1 
    arg2 = 

The `?` marker basically does the same thing as setting `arg2 = NULL` as
the default before [`argitect()`](../reference/argitect.md), but it gets
rid of repeated creating variables with `NULL` values and improves the
readability of the option design (just imaging you have several optional
options).

``` r

arg2 = NULL
argitect(
    "arg1=i", "",
    "arg2=i", ""
)
```

#### Sub-options

For `%{a, b}`, it is possible to set different data modes and types for
`a` and `b`, which we call them sub-options. See the following example.

``` r

argitect(
    "arg1=i%{a,b}",    "",
    "arg2=i%{a=f,b}",  "",
    "arg3=%{a=f,b=s}", ""
)
cat("=== arg1 ===\n")
print(arg1)
cat("=== arg2 ===\n")
print(arg2)
cat("=== arg3 ===\n")
print(arg3)
```

    ~/> Rscript foo.R --arg1 a=1 b=1 --arg2 a=0.1 b=2 --arg3 a=0.05 b=hello

    === arg1 ===
    $a
    [1] 1

    $b
    [1] 1

    === arg2 ===
    $a
    [1] 0.1

    $b
    [1] 2

    === arg3 ===
    $a
    [1] 0.05

    $b
    [1] "hello"

For the three option specifications, `i%{a, b}` is what we have
introduced and requires integer scalars for each sub-option. In
`i%{a=f,b}`, sub-option `a` has its own mode `f`, and `b` still
inherites from `i`. In `%{a=f,b=s}`, no global data mode is available
and each sub-option has its own data mode.

Logical and counting sub-options are also possible.

``` r

argitect(
    "arg=%{a=i,b!,c+}", "",
)
```

Then there are several ways.

    ~/> Rscript foo.R --arg1 a=1 b c c c
    ~/> Rscript foo.R --arg1 a=1 no-b ccc
    ~/> Rscript foo.R --arg1 a=1 !b c3
    ~/> Rscript foo.R --arg1 a=1 b=false c=3

Sub-options can be optional.

``` r

argitect(
    "arg=%{a=i,b?=f}"
)
```

    ~/> Rscript foo.R --arg1 a=1
    ~/> Rscript foo.R --arg1 a=1 b=0.1

Positional sub-options.

``` r

argitect(
    "arg=%{a=i,b=f#}"
)
```

    ~/> Rscript foo.R --arg1 a=1 0.01

Till now, we demonstrated key-value as single scalars. Sub-options allow
vectors of values.

``` r

argitect(
    "arg=%{a=i@,b=s@}", ""
)
```

    ~/> Rscript foo.R --arg a=1,2,3 b=a,b,c
    ~/> Rscript foo.R --arg a=1-3 b=a,b,c
    ~/> Rscript foo.R --arg a="1 2 3" b="a b c"

``` r

argitect(
    "arg=%{a=i@{2,3},b=s@{,3}}", ""
)
```

The inner brackets can be other types as long they are properly pairs
`arg=%{a=i@[2,3]`, `arg=%{a=i@(2,3)`, `arg=%{a=i@<2,3>`.

Positional sub options.

``` r

argitect(
    "num1=%{a=i#{},b=s}", ""
)
```

    ~/> Rscript foo.R --arg 1,2,3 b=hello
    ~/> Rscript foo.R --arg "1 2 3" b=hello

``` r

argitect(
    "arg=%{a=i#{},b=s#{}}", ""
)
```

    ~/> Rscript foo.R --arg 1,2,3 a,b,c
    ~/> Rscript foo.R --arg 1 2 3 a b c

Now to summarize, The syntax for sub-arguments is

    [mode]%{name[|alias...][marker]=[mode][type][range]}

## Where do the arguments go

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

### Arguments after the terminator

Everything after `argitect_options("end_of_options")` (`"--"` by
default) is not parsed: it is exported to the environment as
`.argitect_rest`, a character vector that holds those tokens (empty when
there is no terminator). This is the conventional way to pass arguments
on to another program.

``` r

argitect(
    "input=s", "Input file."
)
cat("input =", input, "\n")
cat("rest  =", paste(.argitect_rest, collapse = " "), "\n")
```

    ~/> Rscript foo.R --input a.txt -- --threads 4 -x

    input = a.txt 
    rest  = --threads 4 -x 

Set `argitect_options("end_of_options")` to `""` to disable the
terminator, or to another string (e.g. `"++"`) to use a different one.

## Default values

Note the format of the default value of an option should be compatible
to the corresponding specification. We will introduce it in later
sections.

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

4.  the `default` argument of [`argitect()`](../reference/argitect.md)
    sets the default values directly in the argument list. A plain value
    is put into the calling environment as if the variable had been
    defined before the call, so `list(foo = 1L)` has the same effect as
    `foo = 1L`, with a higher priority than the variable that is already
    there; it is then handled like any other default: type-checked,
    shown as `[default: ...]` in the help message and overridden by the
    command line.

``` r

argitect("foo=i", "Foo",
    default = list(
        foo = 1L
    )
)
```

A function in `default` is a **computed default**. It is called with the
values of all the arguments (a named list, as for a validator) and its
result is used when the option is not given on the command line, so one
option can default to a value that is derived from another one.

``` r

argitect(
    "input=s",  "Input file.",
    "genome=s", "Genome.",
    "output?=s", "Output file.",
    default = list(
        genome = "hg38",
        output = function(values) {
            paste0(values[["genome"]], ":", basename(values[["input"]]))
        }
    )
)
cat("output =", output, "\n")
```

    ~/> Rscript foo.R --input /data/a.bam

    output = hg38:a.bam 

A value given on the command line (or by `@env` or `@import`) always
wins over a computed default, and an option with a computed default is
labelled `[optional]` in the help message.

## Shell wrapper and vanilla mode

The `@wrapper` directive generates a simple helper shell script.

    $/> Rscript foo.R @wrapper=foo.sh
    $/> Rscript foo.R @wrapper           # print to the terminal

    #!/usr/bin/env bash
    # generated by argitect
    exec Rscript --vanilla "script.R" "$@"

Then the script can be run as:

    ./foo.sh ...
    # instead of Rscript foo.R ...

This feature is helpful when submitting a computatino task to high
performance cluster because most of the job submission systems only
allows jobs presented as shell scripts.

Instead of generating a shell script, a \[shebang\]
(<https://en.wikipedia.org/wiki/Shebang_(Unix)>) line can be added to
the first line of the R script to make it executable.

``` r

#!/usr/bin/env Rscript
library(argitect)

sub_commands(
    "foo!", "Foo."
)
```

    ./foo.R ...

    Rscript --vanilla foo.R ...

``` r

#!/usr/bin/env Rscript --vanilla
...
```

## Summary

| Marker | Meaning         |
|--------|-----------------|
| `?`    | optional option |

| Mode | Meaning |
|----|----|
| `i` | integer, also accepts extended integer notation: `0x`/`0X` hexadecimal, `0b`/`0B` binary, `0`/`0o`/`0O` octal (e.g. `0123`) |
| `f` | numeric |
| `s` | character |
| `l` | logical, mostly internal, use `!` marker instead, see the previous sub-section |

| Type | Meaning                              |
|------|--------------------------------------|
| `$`  | scalar (the default, can be ommited) |
| `#`  | positional                           |
| `@`  | vector                               |
| `%`  | hash (named list)                    |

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

[TABLE]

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
