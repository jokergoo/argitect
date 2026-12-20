# Validate and transform option values

------------------------------------------------------------------------

**argitect** can check and reformat command-line values before they are
exported to the working environment. Two optional arguments of
[`argitect()`](../reference/argitect.md) are used for this:

- `validate` takes a named list of validator functions that check the
  validity of a value,
- `transform` takes a named list of transform functions that rewrite a
  new value.

Both are named by the argument (the first option name if there are
multiple) they act on:

``` r

argitect(
    "genome=s", "Reference genome.",
    "input=s", "Input file.",
    validate  = list(
        genome = validate_enum(c("hg19", "hg38", "mm10"))
    ),
    transform = list(
        input = transform_normalize_path()
    )
)
```

## Validate option values

There are the following built-in validation functions.

### Allowed values

[`validate_enum()`](../reference/validate.md) restricts a value to a
set, and the help message lists the allowed values:

``` r

library(argitect)

argitect(
    "genome=s", "Reference genome.",
    validate = list(
        genome = validate_enum(c("hg19", "hg38", "mm10"))
    )
)
cat("genome =", genome, "\n")
```

    ~\> Rscript foo.R --help

    Usage: Rscript foo.R [options]

    To avoid loading user and site profiles, run with `Rscript --vanilla foo.R`.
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

    ~\> Rscript foo.R --genome hg19

    genome = hg19 

An invalid value is rejected, and a close one is suggested:

    ~\> Rscript foo.R --genome hg83

    Error:
    ! Option '--genome' should be one of: hg19, hg38, mm10 (got 'hg83'). Did you mean 'hg38'?

### Numeric ranges

[`validate_range()`](../reference/validate.md) checks that a numeric
value lies inside `c(lower, upper)`. The range is also shown in the help
message.

``` r

argitect(
    "threads=i", "Number of threads.",
    validate = list(
        threads = validate_range(c(1, 64))
    )
)
cat("thread =", threads, "\n")
```

    ~\> Rscript foo.R --help

    Usage: Rscript foo.R [options]

    To avoid loading user and site profiles, run with `Rscript --vanilla foo.R`.
    Options:
      --threads, -t integer [1-64]
        Number of threads. 
      --help, -h
        Print help message and exit. 
      --version, -v
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

    ~\> Rscript foo.R --threads 8

    thread = 8 

    ~\> Rscript foo.R -threads 128

    Error:
    ! Option '--threads' should be between 1 and 64 (got 128).

### Patterns

[`validate_pattern()`](../reference/validate.md) checks a regular
expression.

``` r

argitect(
    "sample=s", "Sample name.",
    validate = list(
        sample = validate_pattern("^[A-Za-z0-9_]+$")
    )
)
cat("sample =", sample, "\n")
```

    ~\> Rscript foo.R --sample tumor_01

    sample = tumor_01 

    ~\> Rscript foo.R --sample tumor-01

    Error:
    ! Option '--sample' should match '^[A-Za-z0-9_]+$' (got 'tumor-01').

[`validate_pattern()`](../reference/validate.md) also works for `s@`.
The check fails if one element in the specified vector did not pass the
validation.

### Files and directories

[`validate_file()`](../reference/validate.md) checks that a file exists,
is readable, and has one of the allowed extensions.
[`validate_dir()`](../reference/validate.md) does the same for a
directory and can create a missing output directory.

``` r

argitect(
    "input?=s", "Input file.",
    "outdir?=s", "Output directory.",
    validate = list(
        input  = validate_file(extensions = c(".tsv", ".txt")),
        outdir = validate_dir(must_exist = FALSE, create = TRUE)
    )
)
cat("input =", input, "\n")
cat("outdir =", outdir, "\n")
```

A `?` after the name makes an option optional, so a missing `--input`
does not report an error (`NULL` will be assigned to `input`). The
output directory is created when it is missing:

    ~\> Rscript foo.R --outdir result

    input = 
    outdir = result 

A missing input file is reported:

    ~\> Rscript foo.R --input no_such_file.tsv

    Error:
    ! File 'no_such_file.tsv' given to option '--input' does not exist.

### File formats

For the common bioinformatics formats there are validators that also
inspect the content, so a file with the right extension but the wrong
content is reported, and a wrongly compressed file is told apart from a
corrupt one.

| Validator | Checks |
|----|----|
| [`validate_fasta()`](../reference/validate.md) | the file starts with `>` and from the second line are sequences |
| [`validate_fastq()`](../reference/validate.md) | `@` header and `+` separator, and the line count is a multiple of 4 |
| [`validate_vcf()`](../reference/validate.md) | a `##fileformat=VCF` header and the `#CHROM` column line |
| [`validate_bam()`](../reference/validate.md) | a BGZF-compressed BAM (the `BAM\1` magic) |
| [`validate_gff()`](../reference/validate.md) | a `##gff-version` header or 9 tab-separated columns |
| [`validate_gzip()`](../reference/validate.md) | a gzip file; `bgzf = TRUE` also requires BGZF blocks |
| [`validate_nonempty()`](../reference/validate.md) | the file is not empty |
| [`validate_checksum()`](../reference/validate.md) | the MD5 recorded in `<file>.md5`, `<file>.md5sum` or `md5sum.txt` matches |

`gzip = NULL` (the default) detects the compression automatically.
`index = TRUE` additionally requires the index file (`.tbi`/`.csi` for a
VCF, `.bai`/`.bam.bai` for a BAM).

``` r

argitect(
    "fasta=s", "Fasta file.",
    "vcf=s",   "VCF file.",
    "bam=s",   "BAM file.",
    validate = list(
        fasta = validate_fasta(),
        vcf   = validate_vcf(index = TRUE),
        bam   = validate_bam(index = TRUE)
    )
)
```

### Genomic regions

[`validate_genomic_regions()`](../reference/validate.md) checks the
syntax of region strings such as `chr1:1000-2000`, `chr1`, `chr1:1000-`
or `chr1,chr2:1-100`. It only validates the value. The string is not
converted.

``` r

argitect(
    "region=s@", "Genomic regions.",
    validate = list(
        region = validate_genomic_regions()
    )
)
cat("region =", region, "\n")
```

    ~\> Rscript foo.R --region chr1:1-100 chr2:200-300

    region = chr1:1-100 chr2:200-300 

    ~\> Rscript foo.R --region chr1:200-100

    Error:
    ! Option '--region' should be genomic regions like 'chr1:1-100' (invalid: 'chr1:200-100').

### Validate sub-arguments

It is basically the same as normal arguments. Here we use `parent$sub`
to link to validation functions.

``` r

argitect(
    "arg=i%{a, b}", "Arg",
    validate = list(
        "arg$a" = validate_enum(1:3),
        "arg$b" = validate_range(c(10, 20))
    )
)
print(arg)
```

    ~\> Rscript foo.R --arg a=2 b=15

    $a
    [1] 2

    $b
    [1] 15

    ~\> Rscript foo.R --arg a=6 b=15

    Error:
    ! Option '--arg a' should be one of: 1, 2, 3 (got '6').

    ~\> Rscript foo.R --arg a=2 b=5

    Error:
    ! Option '--arg b' should be between 10 and 20 (got 5).

### Cross-argument validation

So far all the built-in validation functions are all single-option
validators, meaning they validate values of a single option. In this
section, there are validation functions that validate options which
depend on other options.

[`validate_exclude()`](../reference/validate.md) forbids two options to
be used together. In this case, options should be declared with `?`
since only one of them is allowed to specify.

The mutual excluded options are explicitely stated in the help message:

``` r

argitect(
    "vcf?=s", "VCF file.",
    "bam?=s", "BAM file.",
    validate = list(
        vcf = validate_exclude("bam")
    )
)
cat("vcf =", vcf, "\n")
cat("bam =", bam, "\n")
```

    ~\> Rscript foo.R --help

    Usage: Rscript foo.R [options]

    To avoid loading user and site profiles, run with `Rscript --vanilla foo.R`.
    Options:
      --vcf character
        VCF file.
        [optional]
        [cannot be used with --bam] 
      --bam, -b character
        BAM file.
        [optional]
        [cannot be used with --vcf] 
      --help, -h
        Print help message and exit. 
      --version
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

    ~\> Rscript foo.R --vcf a.vcf

    vcf = a.vcf 
    bam = 

    ~\> Rscript foo.R --vcf a.vcf --bam b.bam

    Error:
    ! Options '--vcf' and '--bam' cannot be used together.

Note `list(vcf = validate_exclude("bam")` is identical to
`list(bam = validate_exclude("vcf")`.

[`validate_group()`](../reference/validate.md) requires a group of
options to be given together. It takes a vector of names, so
`a = validate_group(c("a", "b", "c"))` (or, equivalently,
`a = validate_group(c("b", "c"))`) makes the three options go together:
either all of them are given, or none of them is. The grouped options
are also declared with `?`.

``` r

argitect(
    "arg1?=i", "Arg1.",
    "arg2?=i", "Arg2.",
    "arg3?=i", "Arg3.",
    validate = list(arg1 = validate_group(c("arg2", "arg3")))
)
cat("arg1 =", arg1, "\n")
cat("arg2 =", arg2, "\n")
cat("arg3 =", arg3, "\n")
```

    ~\> Rscript foo.R --arg1 1 --arg2 2 --arg3 3

    arg1 = 1 
    arg2 = 2 
    arg3 = 3 

    ~\> Rscript foo.R --arg1 1 --arg2 2

    Error:
    ! Options '--arg1' and '--arg2' require option '--arg3'.

The requirement of [`validate_one_of()`](../reference/validate.md) is
weaker that it only requires at least one from the grouped options to be
specified.

``` r

argitect(
    "arg1=i",  "Arg1.",
    "arg2?=i", "Arg2.",
    "arg3?=i", "Arg3.",
    validate = list(arg1 = validate_one_of(c("arg2", "arg3")))
)
cat("arg1 =", arg1, "\n")
cat("arg2 =", arg2, "\n")
cat("arg3 =", arg3, "\n")
```

    ~\> Rscript foo.R --arg1 1

    Error:
    ! At least one of --arg2, --arg3 should be given.

    ~\> Rscript foo.R --arg1 1 --arg3 3

    Error:
    ! Argument 'arg1' is mandatory.

[`validate_group()`](../reference/validate.md) and
[`validate_one_of()`](../reference/validate.md) can be regarded as
having non-directional dependencies.
[`validate_dependencies()`](../reference/validate.md) is
single-directional. It requires the other options to be specified in
advance (from command-line or having default).

``` r

argitect(
    "index?=s", "Index file.",
    "vcf?=s", "VCF file.",
    validate = list(
        index = validate_dependencies("vcf")
    )
)
cat("index =", index, "\n")
cat("vcf =", vcf, "\n")
```

Dependencies are added to the help message.

    ~\> Rscript foo.R --help

    Usage: Rscript foo.R [options]

    To avoid loading user and site profiles, run with `Rscript --vanilla foo.R`.
    Options:
      --index, -i character
        Index file.
        [optional]
        [requires --vcf] 
      --vcf character
        VCF file.
        [optional] 
      --help, -h
        Print help message and exit. 
      --version
        Print version information and exit. 

    Type `Rscript foo.R @show` to show a list of directives for reading, exporting
    parameters and integrating into workflow frameworks.

    ~\> Rscript foo.R --index a.idx --vcf a.vcf

    index = a.idx 
    vcf = a.vcf 

    ~\> Rscript foo.R --vcf a.vcf

    Error:
    ! Option '--index' requires --vcf.

Last, [`validate_le()`](../reference/validate.md) and
[`validate_ge()`](../reference/validate.md) compare its value with the
value from the other option;

``` r

argitect(
    "min?=i", "Minimum value.",
    "max?=i", "Maximum value.",
    validate = list(
        min   = validate_le("max"),
        max   = validate_ge("min")
    )
)
cat("min =", min, "\n")
cat("max =", max, "\n")
```

    ~\> Rscript foo.R --min 1 --max 10

    min = 1 
    max = 10 

    ~\> Rscript foo.R --min 10 --max 1

    Error:
    ! Option '--min' should be <= '--max' (got 10 > 1).

    ~\> Rscript foo.R --min -Inf --max Inf

    min = -Inf 
    max = Inf 

### Writing your own validator

All the built-in validation functions return a validator function, which
is a plain function with two or three arguments:

``` r
# single-option validator
function(name, value) 
# cross-option validator
function(name, value, values)
```

where `name` is the option name, `value` is the parsed value (or its
default), and `values` is a named list of the values of all arguments.
The function returns `NULL`, `TRUE` or a length-zero vector when the
value is acceptable, and a text string is used as the error message.

If an option has multiple names (a main name and several alias names),
they can all be used in `values` to retrieve the corresponding value.
E.g. for a specification `length|size=i`, in the validation function,
`values$length` and `values$size` are identical.

In the next example, the validator function requires `size` to be an
even integer.

``` r

argitect(
    "size=i", "Number of items.",
    validate = list(size = function(name, value) {
        if(value %% 2 == 0) return(NULL)
        paste0("Option '--", name, "' should be an even integer (got ", value, ").")
    })
)
cat("size =", size, "\n")
```

    ~\> Rscript foo.R --size 4

    size = 4 

    ~\> Rscript foo.R --size 5

    Error:
    ! Option '--size' should be an even integer (got 5).

In the next example, the validator needs three arguments. We check
whether the specified day is valid in a given month.

``` r

mday = c(31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31)
argitect(
    "day=i", "Day in a month.",
    "month=i", "Month.",
    validate = list(day = function(name, value, values) {
        if(value <= mday[values$month]) return(NULL)
        paste0("Option '--", name, "' should be <= ", 
            mday[values$month], " (month = ", values$month, ")")
    })
)
cat("month =", month, ", day =", day, "\n")
```

    ~\> Rscript foo.R --month 1 --day 30

    month = 1 , day = 30 

    ~\> Rscript foo.R --month 2 --day 30

    Error:
    ! Option '--day' should be <= 28 (month = 2)

### Validation chain

For an option, it is also possible to apply more than one validations.
The simplest scenario is that for an option of integers, we require both
a maximal bound and a minimal bound where we want to apply both of
[`validate_le()`](../reference/validate.md) and
[`validate_ge()`](../reference/validate.md). There are two ways:

1.  specify multiple validation functions, but using the same option
    name.

``` r

argitect(
    "num=i@", "A list of integers.",
    "min?=i", "Minimum value.",
    "max?=i", "Maximum value.",
    validate = list(
        num = validate_le("max"),
        num = validate_ge("min")
    )
)
cat("num =", num, "\n")
```

    ~\> Rscript foo.R --num 2 3 4 --min 1 --max 5

    num = 2 3 4 

2.  using [`validate_compose()`](../reference/validate.md) to compose
    multiple validation functions into one.

``` r

argitect(
    "num=i@", "A list of integers.",
    "min?=i", "Minimum value.",
    "max?=i", "Maximum value.",
    validate = list(
        num = validate_compose(
            validate_le("max"),
            validate_ge("min")
        )
    )
)
cat("num =", num, "\n")
```

    ~\> Rscript foo.R --num 0 2 4 6 --min 1 --max 5

    Error:
    ! Option '--num' should be <= '--max' (got 0, 2, 4, 6 > 5).

## Transform option values

A transform rewrites a value before it is validated and exported.

### Wildcards

[`transform_glob()`](../reference/transform.md) expands shell wildcards
into the matching file names.

``` r

argitect(
    "input=s@", "Input files.",
    transform = list(
        input = transform_glob()
    )
)
print(input)
```

    ~\> Rscript foo.R --input /private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/*.R

     [1] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/foo.R"             
     [2] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/main.R"            
     [3] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/pipe.R"            
     [4] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/pipe2.R"           
     [5] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/stdin_text.R"      
     [6] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/step1_simplified.R"
     [7] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/step1.R"           
     [8] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/step2_simplified.R"
     [9] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/step2.R"           
    [10] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/sub1.R"            
    [11] "/private/var/folders/kk/3mz0fbm96576_s8wg9xr5fmr0000gn/T/RtmpCLoMYW/temp_libpath183a7957034e/argitect/extdata/sub2.R"            

### Text normalisation

The following transforms work on the text of the values.

- [`transform_lower()`](../reference/transform.md) and
  [`transform_upper()`](../reference/transform.md) change the case,
- [`transform_trim()`](../reference/transform.md) removes surrounding
  whitespace,
- [`transform_replace()`](../reference/transform.md) substitutes a
  regular expression,
- [`transform_add_prefix()`](../reference/transform.md) add prefix to
  the string,
- [`transform_sort()`](../reference/transform.md) and
  [`transform_unique()`](../reference/transform.md) sort and
  deduplicate,
- [`transform_normalize_path()`](../reference/transform.md) turns a path
  into an absolute one.

``` r

argitect(
    "name=s@", "Sample names.",
    "file?=s", "File name.",
    transform = list(
        name = transform_lower(),
        file = transform_normalize_path()
    )
)
print(name)
print(file)
```

`validate.Rmd` is the file name of this vignette.

    ~\> Rscript foo.R --name TumorA TumorB --file validate.Rmd

    [1] "tumora" "tumorb"
    [1] "/Users/guz/project/argitect/vignettes/validate.Rmd"

### Ranges and chromosomes

[`transform_range()`](../reference/transform.md) expands `1-3` into
`1, 2, 3`, and `chr1-chr3` into `chr1, chr2, chr3`. Names that are not a
numeric range, such as `chrX` or `chrM`, are kept as they are.

``` r

argitect(
    "chr=s@", "Chromosomes.",
    transform = list(
        chr = transform_range()
    ),
    validate  = list(
        chr = validate_genomic_regions()
    )
)
print(chr)
```

    ~\> Rscript foo.R --name --chr 1-3 chrX chrM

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
print(chr)
```

    ~\> Rscript foo.R --chr 10 2 1 X Y MT

    [1] "1"  "2"  "10" "X"  "Y"  "MT"

### Units and natural order

[`transform_unit()`](../reference/transform.md) converts a value with a
unit into a plain number, either in bytes (`to = "bytes"`, the default)
or in seconds (`to = "seconds"`). It accepts `b`, `k`, `m`, `g`, `t`,
`p` with an optional `b` or `ib` suffix (so `kb`, `MB` and `GiB` all
work), and `s`, `min`, `h`, `d` for time.

``` r

argitect(
    "size=s", "Size limit.",
    transform = list(size = transform_unit(to = "bytes"))
)
cat("size =", size, "bytes\n")
```

    ~\> Rscript foo.R --size 3kb

    size = 3072 bytes

[`transform_natural_sort()`](../reference/transform.md) sorts strings
the way humans expect, so `chr2` comes before `chr10`. This matters for
file names, where [`transform_chr_sort()`](../reference/transform.md)
cannot help.

``` r

argitect(
    "files=s@", "Input files.",
    transform = list(files = transform_natural_sort())
)
print(files)
```

    ~\> Rscript foo.R --files chr10.fa chr2.fa chr1.fa

    [1] "chr1.fa"  "chr2.fa"  "chr10.fa"

### Writing your own transform

All the built-in tranform functions return a transformer function, which
is a plain function with two arguments:

``` r
function(name, value) 
```

where `name` is the option name, `value` is the value directly from
command-line. The transformer function should return a new value.

In the following, the self-defined tranform function adds `#` to the
input text.

``` r

argitect(
    "tag=s@", "Tags.",
    transform = list(tag = function(name, value) {
        paste0("#", value)
    })
)
print(tag)
```

    ~\> Rscript foo.R --tag a b

    [1] "#a" "#b"

A transform may also declare a third argument,

``` r
function(name, value, values) 
```

and then `values` receives the effective values of all the arguments,
exactly like a cross-argument validator. In the next example, `chr`
requires integers as values, and the transformation adds prefix on it.

``` r

argitect(
    "prefix=s", "Prefix.",
    "chr=i@",   "Integer indicies of chromosomes.",
    transform = list(chr = function(name, value, values) {
        paste(values$prefix, values$chr, sep = "_")
    })
)
cat("chr =", chr, "\n")
```

    ~\> Rscript foo.R --prefix CHROM --chr 1-4

    chr = CHROM_1 CHROM_2 CHROM_3 CHROM_4 

If an option has multiple names (a main name and alias names), they can
all be used in `values` to retrieve corresponding values. E.g. a
specification `length|size=i`, in the transform function,
`values$length` and `values$size` are identical.

### Transform chain

Similar as validation functions, multiple transform functions can be
chained in one of the following two ways. In the following example, we
want the chromosome range to be expanded and sorted.

1.  use a list but repeat the option name.

``` r

argitect(
    "chr=s@", "Chromosomes.",
    transform = list(
        chr = transform_range(),
        chr = transform_add_prefix("chr"),
        chr = transform_chr_sort(),
    )
)
print(tag)
```

2.  use the [`transform_compose()`](../reference/transform.md) function.

``` r

argitect(
    "chr=s@", "Chromosomes.",
    transform = list(
        chr = transform_compose(
            transform_range(),
            transform_add_prefix("chr"),
            transform_chr_sort()
        )
    )
)
print(chr)
```

    ~\> Rscript foo.R --chr 10-12 chrX chr2-4

    [1] "chr2"  "chr3"  "chr4"  "chr10" "chr11" "chr12" "chrX" 

## Session info

``` r

sessionInfo()
```

    R version 4.6.0 (2026-04-24)
    Platform: aarch64-apple-darwin23
    Running under: macOS 27.3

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
     [1] vctrs_0.7.4         cli_3.6.6           rlang_1.3.0        
     [4] xfun_0.63           otel_0.3.0          textshaping_1.1.0  
     [7] jsonlite_2.0.0      glue_1.8.1          htmltools_0.5.9    
    [10] GlobalOptions_0.1.4 ragg_1.6.0          sass_0.5.0         
    [13] rmarkdown_2.32      evaluate_1.0.5      jquerylib_0.1.4    
    [16] fastmap_1.2.0       yaml_2.3.12         lifecycle_1.0.5    
    [19] compiler_4.6.0      fs_2.1.0            htmlwidgets_1.6.4  
    [22] systemfonts_1.3.6   digest_0.6.39       R6_2.6.1           
    [25] pillar_1.11.1       bslib_0.12.0        tools_4.6.0        
    [28] pkgdown_2.2.1       cachem_1.1.0        desc_1.4.3         

\
\
\
\
\
\
