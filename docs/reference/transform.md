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
  returned by the other `transform_*()` functions, or functions of
  `(name, value)`).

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

### Range transform

- `transform_glob()` expands shell wildcards (`"*"`, `"?"`, `"[...]"`)
  into the matching file names with
  [`Sys.glob()`](https://rdrr.io/r/base/Sys.glob.html); values without a
  wildcard are kept as they are (whether they exist is checked by
  [`validate_file()`](validate.md)).

- `transform_range()` expands `"1-7"` into `1, 2, ..., 7` and
  `"chr1-chr7"` into `chr1, ..., chr7`. A reversed range (`"7-1"`) and
  leading zeros (`"01-07"`) are accepted. For an integer or numeric
  vector (`foo=i@`), the range is expanded during parsing, so
  `--foo 1-10` gives `1:10` with or without `transform_range()`.

### Text transform

- `transform_add_prefix()` prepends `prefix` to the values that do not
  start with it already (`ignore.case` makes the check
  case-insensitive),

- `transform_upper()` and `transform_lower()` change the case,

- `transform_trim()` removes surrounding whitespace,

- `transform_replace()` substitutes a regular expression,

- `transform_normalize_path()` turns paths into absolute ones (paths
  that do not exist are returned unchanged); `transform_sort()` and

- `transform_unique()` sort and deduplicate;

- `transform_chr_sort()` sorts chromosomes in the conventional genomic
  order (`1, 2, ..., 10, X, Y, M`, with the `prefix` allowed and
  stripped case-insensitively, and the remaining names afterwards),
  where `prefix` is `"chr"` by default.

An argument can have more than one transform: `transform_compose()`
chains them in the order given, e.g.

    transform = list(
        name = transform_compose(
            transform_trim(),
            transform_upper()
        )
    )

applies `transform_trim()` first and `transform_upper()` second. Several
entries with the same name in the list (`list(name = f1, name = f2)`)
are also applied in order, but `transform_compose()` is clearer.

## Examples

``` r
# range expansion
e = new.env()
argitect("chr=s@", "Chromosomes.", 
    envir = e, argv_str = "--chr 1-3 X",
    transform = list(chr = transform_range()))
e$chr
#> [1] "1" "2" "3" "X"

# wildcard expansion (here against the current directory, no R script)
e = new.env()
argitect("input=s@", "Input files.", 
    envir = e, argv_str = "--input *.R",
    transform = list(input = transform_glob(must_match = FALSE)))
#> Error: Insufficient number of values for 'input': expected at least 1, got 0.
e$input
#> NULL
```
