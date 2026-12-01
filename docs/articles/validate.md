# Validate and transform option values

------------------------------------------------------------------------

**argitect** parses command-line values, and it can also *check* and
*rewrite* them before they are exported to the working environment. Two
optional arguments of [`argitect()`](../reference/argitect.md) are used
for this:

- `validate` takes a named list of validator functions that check the
  meaning of a value, and
- `transform` takes a named list of transform functions that rewrite a
  value.

Both are named by the argument they act on:

``` r

argitect(
    "genome=s", "Reference genome.",
    "input=s", "Input file.",
    validate  = list(genome = validate_enum(c("hg19", "hg38", "mm10"))),
    transform = list(input = transform_normalize_path())
)
```

A transform runs first, then the built-in checks (mandatory arguments
and counts), then the validators, and only then are the values exported.
Because an argument declared with `?` has no value when it is not given,
the examples below print a variable only when it exists.

This vignette introduces the built-in validators and transforms, and
shows how to write your own. Importing and exporting the values is
described in
[`vignette("directive", package = "argitect")`](../articles/directive.md).

## Validate option values

A validator is a function attached to one argument. When the check
fails, it returns a message and [`argitect()`](../reference/argitect.md)
stops with that message; when the value is fine it returns nothing (see
[Writing your own validator](#writing-your-own-validator)).

### Allowed values

[`validate_enum()`](../reference/validate.md) restricts a value to a
set, and the help message lists the allowed values:

``` r

library(argitect)

argitect(
    "genome=s", "Reference genome.",
    validate = list(genome = validate_enum(c("hg19", "hg38", "mm10")))
)
if(!is.null(get0("genome"))) print(genome)
```

    Usage: Rscript foo.R [options]

    Options:
      --genome, -g character {hg19|hg38|mm10}
        Reference genome. 
      --help, -h
        Print help message and exit. 
      --version, -v
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

A valid value is accepted:

    [1] "hg19"

An invalid value is rejected, and a close one is suggested:

    Error:
    ! Option '--genome' should be one of: hg19, hg38, mm10 (got 'hg83'). Did
    you mean 'hg38'?

### Numeric ranges

[`validate_range()`](../reference/validate.md) checks that a numeric
value lies inside `c(lower, upper)`. The range is also shown in the help
message.

``` r

argitect(
    "threads=i", "Number of threads.",
    validate = list(threads = validate_range(c(1, 64)))
)
if(!is.null(get0("threads"))) print(threads)
```

    Usage: Rscript foo.R [options]

    Options:
      --threads, -t integer [1-64]
        Number of threads. 
      --help, -h
        Print help message and exit. 
      --version, -v
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

    [1] 8

    Error:
    ! Option '--threads' should be between 1 and 64 (got 128).

### Patterns

[`validate_pattern()`](../reference/validate.md) checks a regular
expression.

``` r

argitect(
    "sample=s", "Sample name.",
    validate = list(sample = validate_pattern("^[A-Za-z0-9_]+$"))
)
if(!is.null(get0("sample"))) print(sample)
```

    [1] "tumor_01"

    Error:
    ! Option '--sample' should match '^[A-Za-z0-9_]+$' (got 'tumor-01').

### Files and directories

[`validate_file()`](../reference/validate.md) checks that a file exists,
is readable, and has one of the allowed extensions.
[`validate_dir()`](../reference/validate.md) does the same for a
directory and can create a missing output directory.

``` r

argitect(
    "input=s?", "Input file.",
    "outdir=s?", "Output directory.",
    validate = list(
        input  = validate_file(extensions = c(".tsv", ".txt")),
        outdir = validate_dir(must_exist = FALSE, create = TRUE)
    )
)
if(!is.null(get0("input"))) print(input)
if(!is.null(get0("outdir"))) print(outdir)
```

A trailing `?` makes an option optional, so a missing `--input` does not
leave a variable behind, and the output directory is created when it is
missing:

    [1] "result"

A missing input file is reported:

    Error:
    ! File 'no_such_file.tsv' given to option '--input' does not exist.

### Genomic regions

[`validate_genomic_regions()`](../reference/validate.md) checks the
syntax of region strings such as `chr1:1000-2000`, `chr1`, `chr1:1000-`
or `chr1,chr2:1-100`. It only validates the value; the string is not
converted.

``` r

argitect(
    "region=s@", "Genomic regions.",
    validate = list(region = validate_genomic_regions())
)
if(!is.null(get0("region"))) print(region)
```

    [1] "chr1:1-100"   "chr2:200-300"

    Error:
    ! Option '--region' should be genomic regions like 'chr1:1-100' (invalid:
    'chr1:200-100').

### Mutually exclusive options

[`validate_exclude()`](../reference/validate.md) forbids two options to
be used together, and [`validate_pair()`](../reference/validate.md)
requires them to be given together. Both options are declared with `?`,
otherwise an unspecified option would already have a default value and
would always look as if it was given.

``` r

argitect(
    "vcf=s?", "VCF file.",
    "bam=s?", "BAM file.",
    validate = list(vcf = validate_exclude("bam"))
)
if(!is.null(get0("vcf"))) print(vcf)
if(!is.null(get0("bam"))) print(bam)
```

The relationship is also shown in the help message:

    Usage: Rscript foo.R [options]

    Options:
      --vcf character
        VCF file.
        [optional]
        [cannot be used with --bam] 
      --bam, -b character
        BAM file.
        [optional] 
      --help, -h
        Print help message and exit. 
      --version
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

    [1] "a.vcf"

    Error:
    ! Options '--vcf' and '--bam' cannot be used together.

### Dependencies and cross-argument checks

Some validators read the values of the other arguments:

- [`validate_dependencies()`](../reference/validate.md) requires the
  other options whenever this one is given, but not the other way
  around;
- [`validate_le()`](../reference/validate.md) and
  [`validate_ge()`](../reference/validate.md) compare this value with
  another one;
- [`validate_one_of()`](../reference/validate.md) requires at least one
  of the listed options.

``` r

argitect(
    "min=i?", "Minimum value.",
    "max=i?", "Maximum value.",
    "index=s?", "Index file.",
    "vcf=s?", "VCF file.",
    "bam=s?", "BAM file.",
    validate = list(
        min   = validate_le("max"),
        max   = validate_ge("min"),
        index = validate_dependencies("vcf"),
        vcf   = validate_one_of(c("vcf", "bam"))
    )
)
if(!is.null(get0("min"))) print(min)
if(!is.null(get0("max"))) print(max)
```

    [1] 1
    [1] 10

    Error:
    ! Option '--min' should be <= '--max' (got 10 > 1).

    Error:
    ! Option '--index' requires --vcf.

    Error:
    ! At least one of --vcf, --bam should be given.

### Writing your own validator

A validator is a plain function called as `f(name, value)`, where `name`
is the argument name and `value` is the parsed value (or its default). A
cross-argument validator declares a third parameter `values`, the named
list of the values of all arguments. The function returns `NULL`, `TRUE`
or a length-zero vector when the value is acceptable, and any other
value is used as the error message.

``` r

argitect(
    "size=i", "Number of items.",
    validate = list(size = function(name, value) {
        if(value <= 10) return(NULL)
        paste0("Option '--", name, "' should be <= 10 (got ", value, ").")
    })
)
if(!is.null(get0("size"))) print(size)
```

    [1] 5

    Error:
    ! Option '--size' should be <= 10 (got 50).

A validator that looks at another argument declares `values`:

``` r

argitect(
    "min=i?", "Minimum value.",
    "max=i?", "Maximum value.",
    validate = list(min = function(name, value, values) {
        if(value <= values$max) return(NULL)
        paste0("Option '--", name, "' should be <= '--max'.")
    })
)
if(!is.null(get0("min"))) print(min)
```

    Error:
    ! Option '--min' should be <= '--max'.

## Transform option values

A transform rewrites a value before it is validated and exported. This
is useful when the shorthand that is convenient on the command line is
not the form that the analysis code needs.

### Wildcards

[`transform_glob()`](../reference/transform.md) expands shell wildcards
into the matching file names. A value without a wildcard is kept as it
is, an extension filter can be applied, and a pattern that matches no
file is an error.

``` r

argitect(
    "input=s@", "Input files.",
    transform = list(input = transform_glob(extensions = ".txt"))
)
if(!is.null(get0("input"))) print(input)
```

    [1] "/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T//Rtmp3WnqIL/argitect_glob/a.txt"
    [2] "/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T//Rtmp3WnqIL/argitect_glob/b.txt"

### Ranges and chromosomes

[`transform_range()`](../reference/transform.md) expands `1-3` into
`1, 2, 3`, and `chr1-chr3` into `chr1, chr2, chr3`. Names that are not a
numeric range, such as `chrX` or `chrM`, are kept as they are.

``` r

argitect(
    "chr=s@", "Chromosomes.",
    transform = list(chr = transform_range()),
    validate  = list(chr = validate_genomic_regions())
)
if(!is.null(get0("chr"))) print(chr)
```

    [1] "1"    "2"    "3"    "chrX" "chrM"

### Genomic order

[`transform_chr_sort()`](../reference/transform.md) sorts chromosomes in
the conventional genomic order, so that chromosome 10 comes after
chromosome 2, and the sex and mitochondrial chromosomes come last.

``` r

argitect(
    "chr=s@", "Chromosomes.",
    transform = list(chr = transform_chr_sort())
)
if(!is.null(get0("chr"))) print(chr)
```

    [1] "1"  "2"  "10" "X"  "Y"  "MT"

### Text normalisation

The remaining transforms work on the text of the values.
[`transform_lower()`](../reference/transform.md) and
[`transform_upper()`](../reference/transform.md) change the case,
[`transform_trim()`](../reference/transform.md) removes surrounding
whitespace, [`transform_replace()`](../reference/transform.md)
substitutes a regular expression,
[`transform_sort()`](../reference/transform.md) and
[`transform_unique()`](../reference/transform.md) sort and deduplicate,
and [`transform_normalize_path()`](../reference/transform.md) turns a
path into an absolute one.

``` r

argitect(
    "name=s@", "Sample names.",
    "out=s?", "Output prefix.",
    transform = list(
        name = transform_lower(),
        out  = transform_normalize_path()
    )
)
if(!is.null(get0("name"))) print(name)
if(!is.null(get0("out"))) print(out)
```

    [1] "tumora" "tumorb"

### Writing your own transform

A transform is called as `f(name, value)` and returns the new value.

``` r

argitect(
    "tag=s@", "Tags.",
    transform = list(tag = function(name, value) {
        paste0("#", value)
    })
)
if(!is.null(get0("tag"))) print(tag)
```

    [1] "#a" "#b"

## See also

- [`vignette("directive", package = "argitect")`](../articles/directive.md)
  for importing and exporting the values, and for generating templates
  for workflow frameworks.
- [`vignette("help", package = "argitect")`](../articles/help.md) for
  customising the help message.
