# Transforms for parsed argument values

`argitect(transform = ...)` takes a named list of transform functions,
one for each argument, that are called after parsing and before
validation.

## Usage

``` r
transform_compose(...)

transform_glob(extensions = NULL, must_match = TRUE, unique = TRUE)

transform_range(unique = TRUE, prefix = "chr")

transform_upper()

transform_unit(to = c("bytes", "seconds"), base = 1024)

transform_natural_sort()

transform_add_prefix(prefix, ignore.case = FALSE)

transform_lower()

transform_trim()

transform_replace(pattern, replacement)

transform_normalize_path()

transform_sort()

transform_unique()

transform_chr_sort(prefix = "chr")
```

## Arguments

- ...:

  For `transform_compose()`, two or more transform functions (as
  returned by the other `transform_*()` functions, or functions in the
  form of `function(name, value)`/`function(name, value, values)`).

- extensions:

  Only keep files with these extensions, e.g. `c(".bam", ".cram")`.
  `NULL` keeps everything.

- must_match:

  Whether a pattern that matches no file is an error.

- unique:

  Whether to remove duplicated values.

- prefix:

  For `transform_add_prefix()`, `transform_range()` and
  `transform_chr_sort()`, the prefix of a chromosome name (or more
  general, the sequence name, default `"chr"`). It is matched
  case-insensitively in `transform_range()` and can be set to another
  value (e.g. `"chrom"`) or to `""` for a genome whose chromosomes have
  no prefix.

- to:

  For `transform_unit()`, the kind of unit to convert: `"bytes"`
  (`"1.5G"`, `"10MB"`, `"512k"`) or `"seconds"` (`"30min"`, `"2h"`,
  `"1d"`).

- base:

  For `transform_unit()`, the size of one `k` (default 1024, i.e. `k` is
  a kibibyte).

- ignore.case:

  For `transform_add_prefix()`, whether the prefix is matched
  case-insensitively; the values that already start with it are then
  rewritten with the prefix as it is given here (`"CHR1"` becomes
  `"chr1"`).

- pattern, replacement:

  A regular expression and its replacement, passed to
  [`gsub()`](https://rdrr.io/r/base/grep.html).

## Value

A function to be used in the `transform` list of
[`argitect()`](argitect.md).

## Details

See vignette "Validate and transform option values" for details.

## Examples

``` r
# range expansion
e = new.env()
argitect(
    "chr=s@", "Chromosomes.", 
    envir = e, argv_str = "--chr 1-3 X",
    transform = list(chr = transform_range()))
e$chr
#> [1] "1" "2" "3" "X"

# wildcard expansion (here against the current directory, no R script)
e = new.env()
argitect(
    "input=s@", "Input files.", 
    envir = e, argv_str = "--input *.R",
    transform = list(input = transform_glob(must_match = FALSE)))
#> Error: Insufficient number of values for 'input': expected at least 1, got 0.
e$input
#> NULL
```
