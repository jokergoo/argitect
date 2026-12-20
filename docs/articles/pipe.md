# Reading from standard input

------------------------------------------------------------------------

## In text mode

Reading from standard input from upstream command is basically to deal
with special flags. In the following example, the argument `input`
expects a file or a flag representing standard input.

``` r

library(argitect)
argitect(
    "input=s", "input"
)

if(input %in% c("-", "stdin")) {
    cat(readLines(file("stdin")), sep = "\n")
} else {
    cat(readLines(input), sep = "\n")
}
```

Then from command-line, standard input can be set via `-` or `stdin`:

    ~\> echo hello-world | Rscript pipe.R --input -
    ~\> echo hello-world | Rscript pipe.R --input stdin

    hello-world

Which characters to be regarded as flags for standard input is
determined by the script developer. In the previous example, we use `-`
and `stdin`. It is also OK to use something else such as `STDIN`.

`input` can also be set as a positional argument, then no argument name
is needed to specify in the command-line.

``` r

library(argitect)
argitect(
    "input=s#", "input"
)

if(input %in% c("-", "stdin")) {
    cat(readLines(file("stdin")), sep = "\n")
} else {
    cat(readLines(input), sep = "\n")
}
```

The file
[`conf.yaml`](https://github.com/jokergoo/argitect/tree/main/vignettes)
is in the same folder as this document.

    ~\> cat conf.yaml | Rscript pipe.R -
    ~\> cat conf.yaml | Rscript pipe.R stdin

    number: 7
    cutoff: 0.5
    verbose: false
    tag: [x, yy, z]

## In binary mode

If the input stream is in binary mode, simply add an open mode in
[`file()`](https://rdrr.io/r/base/connections.html), then it will create
a connection receiving binary data from standard input.

``` r

file("stdin", "rb")
```

The next is an example. `step1.R` writes the first four rows of the
`iris` data frame in binary mode to the standard output.

``` r

# step1.R
library(argitect)

argitect("output=s", "Output file.") # accepts both path or - flag

raw = serialize(iris[1:4, ], connection = NULL)
if(output == "-") {
    writeBin(raw, pipe("cat", "wb"))
    # or writeBin(raw, file("/dev/stdout", "wb"))
} else {
    saveRDS(raw, output)
}
```

`step2.R` reads from standard input in binary mode.

``` r

# step2.R
library(argitect)

argitect("input=s", "Input file.") # accepts both path or - flag

if(input == "-") {
    raw = readBin(file("stdin", "rb"), what = "raw", n = 1e9)
} else {
    raw = readRDS(input)
}
df = unserialize(raw_data)
print(df)
```

And pipe these two steps:

    ~\> Rscript step1.R --output - | Rscript step2.R --input -

      Sepal.Length Sepal.Width Petal.Length Petal.Width Species
    1          5.1         3.5          1.4         0.2  setosa
    2          4.9         3.0          1.4         0.2  setosa
    3          4.7         3.2          1.3         0.2  setosa
    4          4.6         3.1          1.5         0.2  setosa

## read_stdin() and write_stdout()

To simplify serialization and unserialization the binary data to/from
standard input/output, there are two helper functions
[`read_stdin()`](../reference/write_stdout.md) and
[`write_stdout ()`](../reference/write_stdout.md). The two scripts can
be simplified as:

``` r

# step1.R
library(argitect)

argitect("output=s", "Output file.")

if(output == "-") {
    write_stdout(iris[1:4, ])
}
```

``` r

# step2.R
library(argitect)

argitect("input=s", "Input file.")

if(input == "-") {
    df = read_stdin()
}
print(df)
```

    ~\> Rscript step1.R --output - | Rscript step2.R --input -

      Sepal.Length Sepal.Width Petal.Length Petal.Width Species
    1          5.1         3.5          1.4         0.2  setosa
    2          4.9         3.0          1.4         0.2  setosa
    3          4.7         3.2          1.3         0.2  setosa
    4          4.6         3.1          1.5         0.2  setosa

    library(argitect)
    ln = read_stdin(mode = "text")
    print(ln)

    ~\> cat conf.yaml | Rscript foo.R

    [1] "number: 7"       "cutoff: 0.5"     "verbose: false"  "tag: [x, yy, z]"

\
\
\
\
\
\
\
