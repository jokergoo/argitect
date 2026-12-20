# Validators for parsed argument values

`argitect(validate = ...)` takes a named list of validator functions,
one for each argument, that are called after parsing and after the
built-in checks (mandatory arguments, ranges, defaults). They are meant
for checks that depend on the meaning of a value (is it an allowed
genome build? does the file exist? are two options mutually exclusive?)
rather than on its type.

## Usage

``` r
validate_enum(all)

validate_range(range)

validate_pattern(pattern)

validate_file(must_exist = TRUE, extensions = NULL, readable = TRUE)

validate_dir(must_exist = TRUE, create = FALSE)

validate_group(names)

validate_pair(names)

validate_exclude(other)

validate_genomic_regions(sep = ",")

validate_dependencies(other)

validate_le(other)

validate_ge(other)

validate_one_of(names)

validate_compose(...)

validate_table(
  required = NULL,
  types = NULL,
  header = TRUE,
  sep = "\t",
  check.names = FALSE,
  nrows = 1000L,
  ...
)

validate_bed(
  nlines = 1000L,
  min_cols = 3L,
  max_cols = Inf,
  check_strand = TRUE
)

validate_fasta(must_exist = TRUE, gzip = NULL, min_len = NULL, nlines = 1000)

validate_fastq(must_exist = TRUE, gzip = NULL, n_records = 100)

validate_vcf(must_exist = TRUE, index = FALSE, nlines = 1000)

validate_bam(must_exist = TRUE, index = FALSE)

validate_gff(must_exist = TRUE, nlines = 1000)

validate_gzip(must_exist = TRUE, bgzf = FALSE)

validate_nonempty(must_exist = TRUE)

validate_checksum(must_exist = TRUE)
```

## Arguments

- all:

  Allowed values.

- range:

  Numeric range, `c(lower, upper)`.

- pattern:

  A regular expression the value should match.

- must_exist:

  Whether the file/directory must already exist.

- extensions:

  Allowed file extensions, e.g. `c(".bam", ".cram")`.

- readable:

  Whether the file must be readable.

- create:

  Whether to create the directory when it is missing.

- names:

  The argument names for `validate_group()` (the option the validator is
  attached to may be included, e.g.
  `a = validate_group(c("a", "b", "c"))`) and for `validate_one_of()`.

- other:

  The name of the other argument (for `validate_exclude()`,
  `validate_dependencies()`, `validate_le()` and `validate_ge()`).

- sep:

  For `validate_genomic_regions()`, the separator between multiple
  regions. For `validate_table()`, the column separator passed to
  [`read.table()`](https://rdrr.io/r/utils/read.table.html) (default
  `"\t"`).

- ...:

  For `validate_table()`, further arguments passed to
  [`read.table()`](https://rdrr.io/r/utils/read.table.html). For
  `validate_compose()`, two or more validators (as returned by the other
  `validate_*()` functions, or functions of `(name, value)`).

- required, types:

  For `validate_table()`: the columns that must be present, and a named
  character vector of the expected column types (`"character"`,
  `"numeric"`, `"integer"` or `"logical"`).

- header, check.names, nrows:

  Arguments of `validate_table()` that are passed to
  [`read.table()`](https://rdrr.io/r/utils/read.table.html), with the
  defaults `header = TRUE`, `check.names = FALSE` and `nrows = 1000`, so
  that only the head of a large table is read.

- nlines:

  For `validate_bed()`: the number of records that are checked. A BED
  file can be very large, so only the head of the file is inspected; the
  detailed check belongs in the script.

- min_cols, max_cols:

  For `validate_bed()`: the allowed number of columns of a BED record.

- check_strand:

  Whether `validate_bed()` checks the strand column (which should be
  `+`, `-`, `.` or `*`).

- gzip:

  For `validate_fasta()` and `validate_fastq()`, whether the file has to
  be gzip-compressed (`TRUE`), uncompressed (`FALSE`), or either
  (`NULL`, the default). The compression is detected from the magic
  bytes, not from the file name.

- min_len:

  For `validate_fasta()`, the minimum length of the (first) sequence.

- n_records:

  For `validate_fastq()`, how many records are inspected (default 100).

- index:

  For `validate_vcf()` and `validate_bam()`, whether a sibling index
  (`.tbi`/`.csi`, or `.bai`/`.csi`) must exist.

- bgzf:

  For `validate_gzip()`, whether the file has to be BGZF-compressed (the
  block-gzip format of BAM and bgzip'ed VCF) rather than plain gzip.

## Value

A function to be used in the `validate` list of
[`argitect()`](argitect.md).

## Details

See vignette **"Validate and transform option values"** for details.

## Examples

``` r
e = new.env()
argitect(
    "genome=s", "Reference genome.",
    "input=s", "Input file.",
    envir = e, argv_str = "--genome hg19 --input data.txt",
    validate = list(
        genome = validate_enum(c("hg19", "hg38")),
        input = validate_file(must_exist = FALSE)
    )
)

# an invalid value is reported (here wrapped in try() so that the example
# does not stop with an error)
try(argitect(
    "genome=s", "Reference genome.",
    envir = new.env(), argv_str = "--genome hg100",
    validate = list(genome = validate_enum(c("hg19", "hg38")))
))
#> Error : Option '--genome' should be one of: hg19, hg38 (got 'hg100'). Did you mean 'hg19'?
```
