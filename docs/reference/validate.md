# Validators for parsed argument values

`argitect(validate = ...)` takes a named list of validator functions,
one for each argument, that are called after parsing and after the
built-in checks (mandatory arguments, ranges, defaults). They are meant
for checks that depend on the meaning of a value (is it an allowed
genome build? does the file exist? are two options mutually exclusive?)
rather than on its type.

Several validators can be combined for one argument with
`validate_compose()`: they are checked in the order given, and the first
failure is reported, e.g.
`list(input = validate_compose(validate_file(extensions = ".bam"), validate_exclude("sam")))`.

An entry named after an argument is called with that argument's value.
An entry without a name (or with the name `""`) is a cross-argument
check that is not tied to a single option: `validate_one_of()`,
`validate_exclude()` and the other validators that look at several
options belong there, e.g. `list(validate_one_of(c("vcf", "bam")))`.

A validator that only looks at its own argument has the signature
`function(name, value)`, where `name` is the argument name and `value`
is the value of that argument (the parsed value, or its default). A
cross-argument validator adds a third parameter, `values`, a named list
of the values of all arguments. `values` holds the effective values (a
default is used when an argument was not given), and it carries a
`"given"` attribute with the names of the arguments that were given
explicitly on the command line, in the environment, or in a
configuration file. `validate_exclude()` decides presence from that
attribute, so that a value that only comes from a default does not
count: `--foo a` is fine when `bar` has a default and `--foo` and
`--bar` exclude each other, and only an explicitly given `--bar`
conflicts.

The other validators use the effective value instead. A variable in the
calling environment gives the argument a default: a concrete value (a
scalar, a vector or a list) counts as present, while a variable that is
`NULL` makes the argument truly optional and counts as absent, exactly
like a trailing `?`. So `--bar b` satisfies `validate_pair("foo")` when
`foo` has a concrete default, but not when `foo` is `NULL`.

A validator returns `NULL`, `TRUE` or a length-zero vector when the
value is acceptable. Any other return value is used as the error
message, so a validator has complete freedom over the wording. The
`validate_*()` functions below create such validators.

## Usage

``` r
validate_enum(all)

validate_range(range)

validate_pattern(pattern)

validate_file(must_exist = TRUE, extensions = NULL, readable = TRUE)

validate_dir(must_exist = TRUE, create = FALSE)

validate_pair(other)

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

- other:

  The name of the other argument (for `validate_pair()`,
  `validate_exclude()`, `validate_dependencies()`, `validate_le()` and
  `validate_ge()`).

- sep:

  For `validate_genomic_regions()`, the separator between multiple
  regions. For `validate_table()`, the column separator passed to
  [`read.table()`](https://rdrr.io/r/utils/read.table.html) (default
  `"\t"`).

- names:

  The argument names for `validate_one_of()`.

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

`validate_enum()` checks that all values are in `all`;
`validate_range()` checks that they lie inside `range`;
`validate_pattern()` checks a regular expression; `validate_file()` and
`validate_dir()` check paths (existence, readability, extension) and can
create the directory; `validate_pair()` requires two options to be given
together; `validate_exclude()` forbids giving them together;
`validate_dependencies()` requires `other` to be given whenever this one
is (but not the other way around); `validate_le()` and `validate_ge()`
compare this value with another argument; `validate_one_of()` requires
at least one of the named arguments to be set;
`validate_genomic_regions()` checks that the value looks like a genomic
region (`"chr1"`, `"chr1:1000"`, `"chr1:1000-2000"`, `"chr1:1000-"`,
`"chr1:-2000"`), without changing its storage (it stays a character).
`validate_table()` checks that a table has the required columns with the
expected types (it reads the table with
[`read.table()`](https://rdrr.io/r/utils/read.table.html), the arguments
of which can be given, e.g. `quote` or `comment.char`), and
`validate_bed()` checks the first records of a BED file (at least three
columns, numeric coordinates in order, and a valid strand).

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

# a hand-written validator returns a message, or NULL
e = new.env()
try(argitect("size=i", "Size.", envir = e, argv_str = "--size 100",
    validate = list(size = function(name, value) {
        if(value > 10) paste0("--", name, " must be <= 10 (got ", value, ").")
    })))
#> Error : --size must be <= 10 (got 100).
```
