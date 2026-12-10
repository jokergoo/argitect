test_that("validate_enum()", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    e = new.env()
    argitect("genome=s", "Genome.", envir = e, argv_str = "--genome hg19",
        validate = list(genome = validate_enum(c("hg19", "hg38"))))
    expect_equal(e$genome, "hg19")

    e = new.env()
    expect_error(argitect("genome=s", "Genome.", envir = e, argv_str = "--genome hg83",
        validate = list(genome = validate_enum(c("hg19", "hg38")))),
        "should be one of")
})

test_that("validate_range() and validate_pattern()", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    e = new.env()
    argitect("size=i", "Size.", envir = e, argv_str = "--size 5",
        validate = list(size = validate_range(c(1, 10))))
    expect_equal(e$size, 5L)

    expect_error(argitect("size=i", "Size.", envir = new.env(), argv_str = "--size 50",
        validate = list(size = validate_range(c(1, 10)))), "between 1 and 10")

    expect_error(argitect("name=s", "Name.", envir = new.env(), argv_str = "--name ABC",
        validate = list(name = validate_pattern("^[a-z]+$"))), "should match")
})

test_that("validate_file() and validate_dir()", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    expect_error(argitect("input=s", "Input.", envir = new.env(),
        argv_str = "--input /no/such/file",
        validate = list(input = validate_file())), "does not exist")

    # a file that exists on every platform, whose path contains no space
    existing = tempfile(fileext = ".txt")
    writeLines("x", existing)
    expect_error(argitect("input=s", "Input.", envir = new.env(),
        argv_str = paste("--input", existing),
        validate = list(input = validate_file(must_exist = FALSE, extensions = ".bam"))),
        "extension .bam")

    e = new.env()
    argitect("input=s", "Input.", envir = e, argv_str = paste("--input", existing),
        validate = list(input = validate_file()))
    expect_equal(e$input, existing)

    d = file.path(tempdir(), "argitect_validate_dir")
    unlink(d, recursive = TRUE)
    e = new.env()
    argitect("out=s", "Output.", envir = e, argv_str = paste("--out", d),
        validate = list(out = validate_dir(must_exist = FALSE, create = TRUE)))
    expect_true(dir.exists(d))
})

test_that("validate_pair() and validate_exclude()", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(...) argitect("a!", "A.", "b!", "B.", envir = new.env(), ...)

    expect_error(spec(argv_str = "--a", validate = list(a = validate_pair("b"))),
        "requires option")
    expect_error(spec(argv_str = "--b", validate = list(a = validate_pair("b"))),
        "requires option")
    expect_error(spec(argv_str = "--a --b", validate = list(a = validate_exclude("b"))),
        "cannot be used together")

    expect_error(spec(argv_str = "--a --b", validate = list(a = validate_pair("b"))), NA)
    expect_error(spec(argv_str = "--a", validate = list(a = validate_exclude("b"))), NA)
    expect_error(spec(argv_str = "", validate = list(a = validate_pair("b"))), NA)
})

test_that("validate is checked for its form", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    expect_error(argitect("a=s", "A.", envir = new.env(), argv_str = "--a x",
        validate = list(nope = validate_enum("x"))), "not an argument")
    expect_error(argitect("a=s", "A.", envir = new.env(), argv_str = "--a x",
        validate = list(a = 1)), "contain functions")

    # a hand-written validator gets (value, name, all, given)
    seen = new.env()
    f = function(name, value, values) {
        seen$value = value; seen$name = name
        seen$all = values
        NULL
    }
    argitect("a=s", "A.", "b=s", "B.", envir = new.env(),
        argv_str = "--a x --b y", validate = list(a = f))
    expect_equal(seen$value, "x")
    expect_equal(seen$name, "a")
    expect_equal(seen$all$b, "y")
    expect_equal(seen$all$a, "x")
})

test_that("validators return messages", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    # a hand-written validator has complete freedom over the message
    expect_error(argitect("genome=s", "Genome.", envir = new.env(),
        argv_str = "--genome hg83",
        validate = list(genome = function(name, value) {
            allowed = c("hg19", "hg38")
            if(!value %in% allowed) {
                paste0("Unsupported build '", value, "'; choose from ",
                       paste(allowed, collapse = ", "), ".")
            }
        })), "Unsupported build 'hg83'; choose from hg19, hg38")

    # a two-parameter validator works (values is only passed when declared)
    expect_error(argitect("a=s", "A.", envir = new.env(), argv_str = "--a x",
        validate = list(a = function(name, value) NULL)), NA)

    # returning TRUE or a length-zero vector also means "ok"
    expect_error(argitect("a=s", "A.", envir = new.env(), argv_str = "--a x",
        validate = list(a = function(name, value) TRUE)), NA)
    expect_error(argitect("a=s", "A.", envir = new.env(), argv_str = "--a x",
        validate = list(a = function(name, value) character(0))), NA)

    # a hand-written validator returns a message, or NULL
    expect_error(argitect("size=i", "Size.", envir = new.env(), argv_str = "--size 100",
        validate = list(size = function(name, value) {
            if(value > 10) paste0("--", name, " must be <= 10 (got ", value, ").")
        })), "must be <= 10")

    # a validator may call stop() itself
    expect_error(argitect("a=s", "A.", envir = new.env(), argv_str = "--a x",
        validate = list(a = function(name, value, ...) stop("boom"))), "boom")

    # a cross-argument validator declares values / given
    expect_error(argitect("min=i", "Min.", "max=i", "Max.", envir = new.env(),
        argv_str = "--min 5 --max 1",
        validate = list(min = function(name, value, values) {
            if(value > values$max) paste0("--", name, " must be <= --max (got ",
                value, " > ", values$max, ").")
        })), "must be <= --max")

    # complex values are rendered readably in the built-in messages
    expect_error(argitect("arg=s%", "A hash.", envir = new.env(),
        argv_str = "--arg foo=x --arg bar=y",
        validate = list(arg = validate_enum("z"))), "foo=x, bar=y")
})

test_that("validate_genomic_regions()", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(v) argitect("region=s?", "Region.", envir = new.env(),
        argv_str = paste0("--region ", v),
        validate = list(region = validate_genomic_regions()))

    for(v in c("chr1", "1", "chrM", "chrUn_gl000220", "chr1:1000",
               "chr1:1000-2000", "chr1:1000-", "chr1:-2000", "chr1,chr2:1-100")) {
        expect_error(spec(v), NA)
    }
    for(v in c("chr1:2000-1000", "chr1:x", ":100", "chr1:", "chr1:1-2-3")) {
        expect_error(spec(v), "genomic regions")
    }
})

test_that("validate_exclude() is shown in the help message", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    out = capture.output(argitect("vcf=s?", "VCF.", "bam=s?", "BAM.",
        envir = new.env(), argv_str = "--help",
        validate = list(vcf = validate_exclude("bam"))))
    expect_true(any(grepl("cannot be used with --bam", out, fixed = TRUE)))

    # a plain validator has no constraint line
    out = capture.output(argitect("vcf=s?", "VCF.", envir = new.env(),
        argv_str = "--help", validate = list(vcf = validate_enum(c("a", "b")))))
    expect_false(any(grepl("cannot be used", out, fixed = TRUE)))
})

test_that("validate_enum() suggests a close value", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    expect_error(argitect("genome=s", "G.", envir = new.env(), argv_str = "--genome hg83",
        validate = list(genome = validate_enum(c("hg19", "hg38", "mm10")))),
        "Did\\s+you mean 'hg38'")
    # nothing close enough
    expect_error(argitect("genome=s", "G.", envir = new.env(), argv_str = "--genome zzzz",
        validate = list(genome = validate_enum(c("hg19", "hg38")))),
        "should be one of")
    expect_false(grepl("Did you mean", tryCatch(
        argitect("genome=s", "G.", envir = new.env(), argv_str = "--genome zzzz",
            validate = list(genome = validate_enum(c("hg19", "hg38")))),
        error = function(e) conditionMessage(e))))
})

test_that("validate_dependencies(), validate_le()/ge(), validate_one_of()", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv, validate) argitect("a=s?", "A.", "b=s?", "B.", "c=s?", "C.",
        "min=i?", "Min.", "max=i?", "Max.", envir = new.env(), argv_str = argv,
        validate = validate)

    # a depends on b: a alone fails, b alone is fine
    expect_error(spec("--a x", list(a = validate_dependencies("b"))), "requires")
    expect_error(spec("--b y", list(a = validate_dependencies("b"))), NA)
    expect_error(spec("--a x --b y", list(a = validate_dependencies("b"))), NA)

    # min <= max
    expect_error(spec("--min 1 --max 5", list(min = validate_le("max"))), NA)
    expect_error(spec("--min 5 --max 1", list(min = validate_le("max"))), "should be <=")
    expect_error(spec("--min 5 --max 1", list(max = validate_ge("min"))), "should be >=")

    # one_of: at least one
    expect_error(spec("", list(a = validate_one_of(c("a", "b", "c")))), "At least one of")
    expect_error(spec("--c z", list(a = validate_one_of(c("a", "b", "c")))), NA)
})

test_that("enum and range are shown in the help message", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    out = capture.output(argitect("genome=s?", "Genome.", "threads=i?", "Threads.",
        envir = new.env(), argv_str = "--help",
        validate = list(genome = validate_enum(c("hg19", "hg38")),
                        threads = validate_range(c(1, 64)))))
    txt = paste(out, collapse = "\n")
    expect_match(txt, "{hg19|hg38}", fixed = TRUE)
    expect_match(txt, "[1-64]", fixed = TRUE)
})

test_that("validate_table() checks the columns of a table", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    tf = tempfile(fileext = ".tsv")
    writeLines(c("sample\tfastq_1\tfastq_2",
                 "s1\ta1.fq\ta2.fq",
                 "s2\tb1.fq\tb2.fq"), tf)

    v = list(samples = validate_table(required = c("sample", "fastq_1"),
        types = c(sample = "character")))

    e = new.env()
    argitect("samples=s?", "Sample sheet.", envir = e,
        argv_str = paste("--samples", tf), validate = v)
    expect_equal(e$samples, tf)

    bad = tempfile(fileext = ".tsv")
    writeLines(c("sample\tfq1", "s1\ta.fq"), bad)
    expect_error(argitect("samples=s?", "Sample sheet.", envir = new.env(),
        argv_str = paste("--samples", bad), validate = v), "missing column")

    bad2 = tempfile(fileext = ".tsv")
    writeLines(c("sample\tn", "s1\tx"), bad2)
    expect_error(argitect("samples=s?", "Sample sheet.", envir = new.env(),
        argv_str = paste("--samples", bad2),
        validate = list(samples = validate_table(types = c(n = "numeric")))),
        "should be numeric")
})

test_that("validate_bed() checks BED records", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    bf = tempfile(fileext = ".bed")
    writeLines(c("# a comment", "chr1\t1\t100", "chr2\t200\t300\tname\t0\t+"), bf)

    e = new.env()
    argitect("bed=s?", "BED file.", envir = e, argv_str = paste("--bed", bf),
        validate = list(bed = validate_bed()))
    expect_equal(e$bed, bf)

    b2 = tempfile(fileext = ".bed")
    writeLines("chr1\t500\t100", b2)
    expect_error(argitect("bed=s?", "BED file.", envir = new.env(),
        argv_str = paste("--bed", b2), validate = list(bed = validate_bed())),
        "greater than end")

    b3 = tempfile(fileext = ".bed")
    writeLines("chr1\t1\t100\tn\t0\tX", b3)
    expect_error(argitect("bed=s?", "BED file.", envir = new.env(),
        argv_str = paste("--bed", b3), validate = list(bed = validate_bed())),
        "strand should be")

    b4 = tempfile(fileext = ".bed")
    writeLines("chr1\t1", b4)
    expect_error(argitect("bed=s?", "BED file.", envir = new.env(),
        argv_str = paste("--bed", b4), validate = list(bed = validate_bed())),
        "needs at least 3")
})

test_that("a default does not make an option count as given", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    # "--foo a" is fine when "--bar" only has a default
    e = list2env(list(bar = "b"))
    argitect("foo=s", "Foo.", "bar=s", "Bar.", envir = e, argv_str = "--foo a",
        validate = list(foo = validate_exclude("bar")))
    expect_equal(e$foo, "a")
    expect_equal(e$bar, "b")

    # two explicit options are still excluded
    e = list2env(list(bar = "b"))
    expect_error(argitect("foo=s", "Foo.", "bar=s", "Bar.", envir = e,
        argv_str = "--foo a --bar c",
        validate = list(foo = validate_exclude("bar"))), "cannot be used together")

    # an environment value does count as given
    Sys.setenv(ARGITECT_BAR = "x")
    on.exit(Sys.unsetenv("ARGITECT_BAR"), add = TRUE)
    e = list2env(list(bar = "b"))
    expect_error(argitect("foo=s", "Foo.", "bar=s", "Bar.", envir = e,
        argv_str = "--foo a @env",
        validate = list(foo = validate_exclude("bar"))), "cannot be used together")

    # one_of is satisfied by a default
    e = list2env(list(vcf = "v.vcf", bam = "b.bam"))
    argitect("vcf=s", "VCF.", "bam=s", "BAM.", envir = e, argv_str = "",
        validate = list(vcf = validate_one_of(c("vcf", "bam"))))
    expect_equal(e$bam, "b.bam")
})

test_that("a variable that is NULL makes an argument truly optional", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    # a concrete default counts as present for validate_pair()
    e = list2env(list(foo = "x"))
    argitect("foo=s", "Foo.", "bar=s?", "Bar.", envir = e, argv_str = "--bar b",
        validate = list(bar = validate_pair("foo")))
    expect_equal(e$bar, "b")
    expect_equal(e$foo, "x")

    # a NULL variable does not: the argument is optional and absent
    e = list2env(list(foo = NULL))
    expect_error(argitect("foo=s", "Foo.", "bar=s?", "Bar.", envir = e,
        argv_str = "--bar b", validate = list(bar = validate_pair("foo"))),
        "requires option '--foo'")

    # and it is shown as optional in the help message
    e = list2env(list(foo = NULL))
    out = capture.output(argitect("foo=s", "Foo.", envir = e, argv_str = "--help"))
    expect_match(paste(out, collapse = "\n"), "[optional]", fixed = TRUE)
})

test_that("a cross-argument validator can be given without a name", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = list("vcf=s?", "VCF.", "bam=s?", "BAM.", "genome=s", "Genome.")
    v = list(genome = validate_enum(c("hg19", "hg38")),
             validate_one_of(c("vcf", "bam")))

    # the unnamed entry is a cross-argument check, not one option's check
    e = new.env()
    expect_error(do.call(argitect, c(spec, list(envir = e,
        argv_str = "--genome hg19", validate = v))), "At least one of")

    e = new.env()
    do.call(argitect, c(spec, list(envir = e,
        argv_str = "--genome hg19 --vcf a.vcf", validate = v)))
    expect_equal(e$vcf, "a.vcf")
    expect_true(is.null(e$bam))

    # an omitted optional argument is NULL in the calling environment
    e = new.env()
    do.call(argitect, c(spec, list(envir = e, argv_str = "--genome hg19")))
    expect_true(exists("vcf", envir = e, inherits = FALSE))
    expect_true(is.null(e$vcf))
})

test_that("validate_bed() only checks the head of the file", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    # an invalid record after the first `nlines` records is not looked at
    f = tempfile(fileext = ".bed")
    writeLines(c("chr1\t1\t100", "chr2\t1\t100", "chr3\t1\t100", "chr4\t500\t100"), f)

    expect_equal(argitect("bed=s?", "BED.", envir = new.env(),
        argv_str = paste("--bed", f), validate = list(bed = validate_bed(nlines = 3)))$bed$value, f)
    expect_error(argitect("bed=s?", "BED.", envir = new.env(),
        argv_str = paste("--bed", f), validate = list(bed = validate_bed(nlines = 10))),
        "greater than end")

    # "*" is a valid strand, like "."
    f2 = tempfile(fileext = ".bed")
    writeLines(c("chr1\t1\t100\tn\t0\t*", "chr2\t1\t100\tn\t0\t."), f2)
    expect_equal(argitect("bed=s?", "BED.", envir = new.env(),
        argv_str = paste("--bed", f2), validate = list(bed = validate_bed()))$bed$value, f2)

    # comments, track and blank lines are skipped
    f3 = tempfile(fileext = ".bed")
    writeLines(c("# a comment", "track name=x", "", "chr1\t1\t100"), f3)
    expect_equal(argitect("bed=s?", "BED.", envir = new.env(),
        argv_str = paste("--bed", f3), validate = list(bed = validate_bed()))$bed$value, f3)
})

test_that("validate_table() passes its arguments to read.table()", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    # header = FALSE
    f = tempfile()
    writeLines(c("s1\ta.fq", "s2\tb.fq"), f)
    e = new.env()
    argitect("samples=s?", "Samples.", envir = e, argv_str = paste("--samples", f),
        validate = list(samples = validate_table(header = FALSE, required = "V2")))
    expect_equal(e$samples, f)

    # sep and other read.table() arguments through "..."
    f2 = tempfile()
    writeLines(c("preamble", "sample,n", "s1,1"), f2)
    e = new.env()
    argitect("samples=s?", "Samples.", envir = e, argv_str = paste("--samples", f2),
        validate = list(samples = validate_table(sep = ",", skip = 1,
            required = "sample")))
    expect_equal(e$samples, f2)

    # nrows limits how much of the table is read
    f3 = tempfile()
    writeLines(c("sample,n", "s1,1", "s2,x"), f3)
    e = new.env()
    argitect("samples=s?", "Samples.", envir = e, argv_str = paste("--samples", f3),
        validate = list(samples = validate_table(sep = ",", types = c(n = "numeric"),
            nrows = 1)))
    expect_equal(e$samples, f3)
    expect_error(argitect("samples=s?", "Samples.", envir = new.env(),
        argv_str = paste("--samples", f3),
        validate = list(samples = validate_table(sep = ",", types = c(n = "numeric"),
            nrows = 100))), "should be numeric")
})

test_that("validate_compose() chains validators for one argument", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    bam = tempfile(fileext = ".bam"); writeLines("x", bam)

    v = list(input = validate_compose(validate_file(must_exist = TRUE),
                                      validate_enum(c("a", "b"))))

    # the first failure is reported
    expect_error(argitect("input=s?", "Input.", envir = new.env(),
        argv_str = "--input nope.bam", validate = v), "does not exist")
    expect_error(argitect("input=s?", "Input.", envir = new.env(),
        argv_str = paste("--input", bam), validate = v), "should be one of")

    # the help message keeps the metadata of the parts
    out = capture.output(argitect("input=s?", "Input.", envir = new.env(),
        argv_str = "--help",
        validate = list(input = validate_compose(validate_file(must_exist = FALSE),
                                                 validate_enum(c("a", "b"))))))
    expect_match(paste(out, collapse = "\n"), "{a|b}", fixed = TRUE)

    # a cross-argument validator can be part of the chain
    v2 = list(input = validate_compose(validate_file(must_exist = FALSE),
                                       validate_exclude("sam")))
    e = new.env()
    argitect("input=s?", "Input.", "sam=s?", "SAM.", envir = e,
        argv_str = "--input x.txt", validate = v2)
    expect_equal(e$input, "x.txt")
    expect_error(argitect("input=s?", "Input.", "sam=s?", "SAM.", envir = new.env(),
        argv_str = "--input x.txt --sam y.sam", validate = v2),
        "cannot be used together")

    expect_error(validate_compose(validate_file(), 1), "takes validator functions")
})

test_that("validate_group() accepts a group of options", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = list("a=s?", "A.", "b=s?", "B.", "c=s?", "C.", "d=s?", "D.")
    v = list(a = validate_group(c("b", "c")))

    run = function(argv, validate = v, defaults = list()) {
        e = list2env(defaults)
        for(nm in c("a", "b", "c", "d")) {
            if(!nm %in% names(defaults)) {
                if(exists(nm, envir = e, inherits = FALSE)) rm(list = nm, envir = e)
            }
        }
        do.call(argitect, c(spec, list(envir = e, argv_str = argv, validate = validate)))
        e
    }

    # all or none
    expect_equal(run("")$a, NULL)
    expect_error(run("--a 1"), "requires options '--b' and '--c'")
    expect_error(run("--a 1 --b 2"), "Options '--a' and '--b' require option '--c'")
    expect_error(run("--b 2 --c 3"), "Options '--b' and '--c' require option '--a'")
    expect_equal(run("--a 1 --b 2 --c 3")$c, "3")

    # a concrete default counts as present, a NULL one does not
    expect_error(run("--c 3", defaults = list(a = "x")),
        "Options '--a' and '--c' require option '--b'")
    expect_equal(run("--b 2 --c 3", defaults = list(a = "x"))$a, "x")

    # the group may list the attached option itself, and two members keep the
    # original wording
    expect_error(run("--a 1", validate = list(a = validate_group(c("a", "b")))),
        "Option '--a' requires option '--b'")
    expect_error(run("--a 1", validate = list(a = validate_pair("b"))),
        "Option '--a' requires option '--b'")

    # a member that is not an argument is reported
    expect_error(run("--a 1", validate = list(a = validate_group(c("b", "zz")))),
        "not an argument")

    # four members
    v4 = list(a = validate_group(c("b", "c", "d")))
    expect_error(run("--a 1 --c 3", validate = v4),
        "Options '--a' and '--c' require options '--b' and '--d'")
    expect_equal(run("--a 1 --b 2 --c 3 --d 4", validate = v4)$d, "4")
})

test_that("a validator can address one key of a hash", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = list("arg=i%{a=i, b=i}", "Hash.")
    run = function(validate, argv) {
        e = new.env()
        do.call(argitect, c(spec, list(envir = e, argv_str = argv, validate = validate)))
        e
    }

    # a range on one key, an enumeration on another
    v = list(`arg$a` = validate_range(c(1, 10)))
    expect_error(run(v, "--arg a=99 b=2"), "Option '--arg a' should be between 1 and 10")
    expect_equal(run(v, "--arg a=5 b=2")$arg, list(a = 5L, b = 2L))

    v = list(`arg$b` = validate_enum(c(1, 2, 3)))
    expect_error(run(v, "--arg a=1 b=9"), "Option '--arg b' should be one of: 1, 2, 3")
    expect_equal(run(v, "--arg a=1 b=3")$arg, list(a = 1L, b = 3L))

    # a key that is missing is skipped
    expect_equal(run(v, "--arg a=1 b=3")$arg$b, 3L)

    # a free hash addresses any key
    expect_error(argitect("arg=i%", "Hash.", envir = new.env(), argv_str = "--arg x=99",
        validate = list(`arg$x` = validate_range(c(1, 10)))),
        "Option '--arg x' should be between 1 and 10")

    # a vector sub-argument is checked as a whole
    expect_error(argitect("arg=i%{tag=@}", "Hash.", envir = new.env(), argv_str = "--arg tag=1,99",
        validate = list(`arg$tag` = validate_range(c(1, 10)))),
        "Option '--arg tag' should be between 1 and 10")

    # an unknown key and a non-hash argument are reported
    expect_error(run(list(`arg$zz` = validate_range(c(1, 10))), "--arg a=1 b=2"),
        "not a sub-argument of 'arg'")
    expect_error(argitect("arg=i", "Scalar.", envir = new.env(), argv_str = "--arg 1",
        validate = list(`arg$x` = validate_range(c(1, 10)))),
        "is not a hash")

    # the name without $ still addresses the whole hash
    e = new.env()
    argitect("arg=i%{a=i}", "Hash.", envir = e, argv_str = "--arg a=1",
        validate = list(arg = function(name, value, values) {
            if(!identical(names(value), "a")) "Option '--arg' should have one key 'a'."
        }))
    expect_equal(e$arg, list(a = 1L))
})

test_that("an exclusion is shown on both sides of the help message", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = list("vcf?=s", "VCF file.", "bam?=s", "BAM file.")
    help_text = function(validate) {
        paste(capture.output(do.call(argitect, c(spec, list(envir = new.env(),
            argv_str = "--help", validate = validate)))), collapse = "\n")
    }

    # whichever side carries the validator, both options mention it
    for(v in list(list(vcf = validate_exclude("bam")), list(bam = validate_exclude("vcf")))) {
        h = help_text(v)
        expect_match(h, "[cannot be used with --bam]", fixed = TRUE)
        expect_match(h, "[cannot be used with --vcf]", fixed = TRUE)
    }

    # and the check itself is symmetric
    for(v in list(list(vcf = validate_exclude("bam")), list(bam = validate_exclude("vcf")))) {
        expect_error(do.call(argitect, c(spec, list(envir = new.env(),
            argv_str = "--vcf a.vcf --bam b.bam", validate = v))),
            "cannot be used together")
    }

    # a dependency is one-directional and is only shown on the requiring side
    h = help_text(list(vcf = validate_dependencies("bam")))
    expect_match(h, "[requires --bam]", fixed = TRUE)
    expect_false(grepl("[requires --vcf]", h, fixed = TRUE))
})

test_that("the file-format validators check the content of a file", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    d = tempfile("argitect_fmt_"); dir.create(d)
    p = function(...) file.path(d, ...)
    writeLines(c(">chr1", "ACGTACGT", ">chr2", "ACGT"), p("a.fa"))
    con = gzfile(p("a.fa.gz"), "wt"); writeLines(c(">chr1", "ACGT"), con); close(con)
    writeLines(c("@r1", "ACGT", "+", "IIII", "@r2", "AC", "+", "II"), p("a.fq"))
    writeLines(c("##fileformat=VCFv4.2",
                 "#CHROM\tPOS\tID\tREF\tALT\tQUAL\tFILTER\tINFO",
                 "chr1\t1\t.\tA\tT\t.\t.\t."), p("a.vcf"))
    writeLines(c("##gff-version 3", "chr1\tsrc\tgene\t1\t100\t.\t+\t.\tID=g1"), p("a.gff"))
    writeLines("plain text", p("fake.gz"))
    file.create(p("empty.txt"))
    writeLines("not a fasta", p("bad.fa"))
    # a gzip stream whose payload starts with "BAM\1"
    con = gzfile(p("real.bam"), "wb")
    writeBin(c(charToRaw("BAM\1"), charToRaw(paste(rep("x", 100), collapse = ""))), con)
    close(con)
    writeLines(paste(unname(tools::md5sum(p("a.fa"))), " a.fa"), p("md5sum.txt"))

    ok = function(validate, file) {
        expect_error(argitect("x=s@", "X.", envir = new.env(), argv_str = paste("--x", file),
            validate = list(x = validate)), NA)
    }
    bad = function(validate, file, msg) {
        expect_error(argitect("x=s@", "X.", envir = new.env(), argv_str = paste("--x", file),
            validate = list(x = validate)), msg)
    }

    # FASTA
    ok(validate_fasta(), p("a.fa"))
    ok(validate_fasta(), p("a.fa.gz"))
    bad(validate_fasta(), p("bad.fa"), "is not a FASTA file")
    bad(validate_fasta(gzip = TRUE), p("a.fa"), "should be gzip-compressed")
    bad(validate_fasta(min_len = 100), p("a.fa"), "shorter than 100")

    # FASTQ
    ok(validate_fastq(), p("a.fq"))
    bad(validate_fastq(), p("a.fa"), "is not a FASTQ file")

    # VCF
    ok(validate_vcf(), p("a.vcf"))
    bad(validate_vcf(), p("a.gff"), "is not a VCF file")
    bad(validate_vcf(index = TRUE), p("a.vcf"), "has no index")

    # GFF
    ok(validate_gff(), p("a.gff"))
    bad(validate_gff(), p("a.vcf"), "is not a GFF file")

    # gzip / nonempty / checksum / BAM
    ok(validate_gzip(), p("a.fa.gz"))
    bad(validate_gzip(), p("fake.gz"), "should be gzip-compressed")
    ok(validate_nonempty(), p("a.fa"))
    bad(validate_nonempty(), p("empty.txt"), "is empty")
    ok(validate_checksum(), p("a.fa"))
    # a wrong checksum, and a file without any checksum next to it
    dir.create(p("bad"))
    file.copy(p("a.fa"), p("bad/a.fa"))
    writeLines(paste("00000000000000000000000000000000", " a.fa"), p("bad/md5sum.txt"))
    bad(validate_checksum(), p("bad/a.fa"), "wrong checksum")
    bad(validate_checksum(), p("a.fq"), "No checksum found")
    ok(validate_bam(), p("real.bam"))
    bad(validate_bam(), p("a.fa"), "is not a BAM file")

    # a missing file is reported by every one of them
    bad(validate_fasta(), p("nope.fa"), "does not exist")
    bad(validate_bam(), p("nope.bam"), "does not exist")
})

test_that("validators and transforms may be attached to any name of an argument", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    # the first name and an alias are the same argument
    expect_error(argitect("length|size=i", "L.", envir = new.env(), argv_str = "--size 99",
        validate = list(size = validate_range(c(1, 10)))),
        "Option '--length' should be between 1 and 10")

    e = new.env()
    argitect("length|size=i", "L.", envir = e, argv_str = "--size 5",
        transform = list(size = function(name, value) value * 2))
    expect_equal(e$length, 10L)

    # cross-argument validators resolve aliases as well
    expect_error(argitect("vcf|v=s?", "V.", "bam|b=s?", "B.", envir = new.env(),
        argv_str = "--v a.vcf --b b.bam", validate = list(v = validate_exclude("b"))),
        "cannot be used together")
    expect_error(argitect("min|a=i", "A.", "max|b=i", "B.", envir = new.env(),
        argv_str = "--a 5 --b 3", validate = list(a = validate_le("b"))),
        "should be <= '--max'")
    expect_error(argitect("a|aa=s?", "A.", "b|bb=s?", "B.", envir = new.env(),
        argv_str = "", validate = list(validate_one_of(c("aa", "bb")))),
        "At least one of --a, --b")
    expect_error(argitect("a|aa=s?", "A.", "b|bb=s?", "B.", envir = new.env(),
        argv_str = "--aa 1", validate = list(a = validate_dependencies("bb"))),
        "requires --b")

    # a key of a hash may be addressed through an alias of the hash, and the
    # message uses the first name
    expect_error(argitect("arg|a=i%{x=i}", "H.", envir = new.env(), argv_str = "--a x=99",
        validate = list("a$x" = validate_range(c(1, 10)))),
        "Option '--arg x' should be between 1 and 10")
})

test_that("`values` can be indexed by any name of an argument", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    seen = NULL
    argitect("vcf|v=s?", "V.", "bam|b=s?", "B.", "out|o=s?", "O.",
        envir = new.env(), argv_str = "--v a.vcf --b b.bam",
        validate = list(v = function(name, value, values) {
            seen <<- list(
                cls = class(values),
                nms = names(values),
                n = length(values),
                first = values[["vcf"]],
                alias = values[["v"]],
                dollar = values$b,
                subset = values[c("v", "b")],
                given_alias = argitect:::is_given(values, "b"),
                given_missing = argitect:::is_given(values, "o"))
            NULL
        }))

    expect_identical(seen$cls, c("option_values", "list"))
    expect_identical(seen$nms, c("vcf", "bam", "out", "help", "version"))
    expect_equal(seen$n, 5L)
    expect_identical(seen$first, "a.vcf")
    expect_identical(seen$alias, "a.vcf")
    expect_identical(seen$dollar, "b.bam")
    expect_identical(unlist(seen$subset), c(vcf = "a.vcf", bam = "b.bam"))
    expect_true(seen$given_alias)
    expect_false(seen$given_missing)

    # transforms and computed defaults see the same object
    e = new.env()
    argitect("foo|f=s?", "F.", "bar|b=s?", "B.", "out?=s", "O.", envir = e,
        argv_str = "--f 1 --b 2",
        transform = list(out = function(name, value, values) {
            paste0(values[["f"]], "-", values[["b"]])
        }))
    expect_equal(e$out, "1-2")

    e = new.env()
    argitect("foo|f=s?", "F.", "out?=s", "O.", envir = e, argv_str = "--f 1",
        default = list(out = function(values) paste0(values[["f"]], "!")))
    expect_equal(e$out, "1!")
})
