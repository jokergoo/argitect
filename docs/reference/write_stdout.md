# Write and read R objects on standard input and output

`write_stdout()` serializes an R object and writes it to standard output
so that it can be read by `read_stdin()` in another R process.
`read_stdin()` reads the complete standard input and restores the R
object.

## Usage

``` r
write_stdout(x)

read_stdin(mode = c("binary", "text"), encoding = getOption("encoding"))
```

## Arguments

- x:

  An R object.

- mode:

  If the reading mode is `"test"`,
  [`readLines()`](https://rdrr.io/r/base/readLines.html) is internally
  used.

- encoding:

  Encoding of the text to read.

## Value

`write_stdout()` returns `NULL`, invisibly. `read_stdin()` returns the
unserialized R object.

## Details

On Unix-alike platforms `write_stdout()` writes the object in R's binary
serialization format. On Windows, where the standard output connection
is text-only, it first looks for `powershell.exe` (or `pwsh.exe`) and
uses PowerShell to copy standard input to standard output in binary
mode. If PowerShell is not available, the object is serialized in ASCII
form and written directly to
[`stdout()`](https://rdrr.io/r/base/showConnections.html) in text mode.

## Examples

``` r
if (FALSE) { # \dontrun{
# step1.R
library(argitect)
write_stdout(iris[1:4, ])

# step2.R
library(argitect)
print(read_stdin())

# Rscript step1.R | Rscript step2.R
} # }
```
