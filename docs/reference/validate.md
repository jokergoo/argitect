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

## Value

A function to be used in the `validate` list of
[`argitect()`](argitect.md).

## Details

### Addressing a key of a hash

A validator named `"arg$key"` is applied to one key of a hash, using the
same syntax as the `"arg$key"` specifications that describe the keys:

    argitect(
        "arg=i%{a=i, b=i}", "Hash.",
        validate = list(
            "arg$a" = validate_range(c(1, 10)),
            "arg$b" = validate_enum(c(1, 2, 3))
        )
    )

The message names the key, e.g.
`Option '--arg$a' should be between 1 and 10`. This works for a declared
key set and for a free hash (`arg=i%`), and for scalar, positional and
vector sub-arguments; a key that is not given is skipped, like an
argument that is not given. The name without `$` (`list(arg = ...)`)
still addresses the whole hash, whose value is a list.

### Single option validator

- `validate_enum()` checks that all values are in `all`;

- `validate_range()` checks that they lie inside `range`;

- `validate_pattern()` checks a regular expression; `validate_file()`
  and

- `validate_dir()` check paths (existence, readability, extension) and
  can create the directory;

- `validate_genomic_regions()` checks that the value looks like a
  genomic region (`"chr1"`, `"chr1:1000"`, `"chr1:1000-2000"`,
  `"chr1:1000-"`, `"chr1:-2000"`), without changing its storage (it
  stays a character).

- `validate_table()` checks that a table has the required columns with
  the expected types (it reads the table with
  [`read.table()`](https://rdrr.io/r/utils/read.table.html), the
  arguments of which can be given, e.g. `quote` or `comment.char`),;

- `validate_bed()` checks the first records of a BED file (at least
  three columns, numeric coordinates in order, and a valid strand).

### Cross-argument validator

- `validate_group()` requires a group of options to be given together
  (the group is the argument the validator is attached to plus `names`,
  so `a = validate_group(c("a", "b", "c"))` and
  `a = validate_group(c("b", "c"))` both make `a`, `b` and `c` go
  together);

- `validate_exclude()` forbids giving them together;

- `validate_dependencies()` requires `other` to be given whenever this
  one is (but not the other way around);

- `validate_le()` and `validate_ge()` compare this value with another
  argument; `validate_one_of()` requires at least one of the named
  arguments to be set;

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
#> Error : Option '--genome' should be one of: hg19, hg38 (got 'hg100'). Did you
#> mean 'hg19'?
```
