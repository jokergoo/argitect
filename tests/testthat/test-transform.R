test_that("transform_glob() expands wildcards into files", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    d = tempfile("argitect_glob_")
    dir.create(d)
    for(f in c("a.txt", "b.txt", "c.csv")) file.create(file.path(d, f))

    e = new.env()
    argitect("input=s@", "Input.", envir = e,
        argv_str = paste0("--input ", d, "/*.txt"),
        transform = list(input = transform_glob()))
    expect_equal(basename(e$input), c("a.txt", "b.txt"))

    # a value without a wildcard is kept as it is
    e = new.env()
    argitect("input=s@", "Input.", envir = e,
        argv_str = paste0("--input ", d, "/a.txt"),
        transform = list(input = transform_glob()))
    expect_equal(e$input, file.path(d, "a.txt"))

    # extension filter and unique
    e = new.env()
    argitect("input=s@", "Input.", envir = e,
        argv_str = paste0("--input ", d, "/* ", d, "/*.txt"),
        transform = list(input = transform_glob(extensions = ".txt")))
    expect_equal(basename(e$input), c("a.txt", "b.txt"))

    # a pattern matching nothing is an error
    expect_error(argitect("input=s@", "Input.", envir = new.env(),
        argv_str = paste0("--input ", d, "/*.nope"),
        transform = list(input = transform_glob())), "matched no file")
})

test_that("transform_glob() runs before validate", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    d = tempfile("argitect_glob2_")
    dir.create(d)
    file.create(file.path(d, "x.bam"))

    e = new.env()
    argitect("input=s@", "Input.", envir = e,
        argv_str = paste0("--input ", d, "/*.bam"),
        transform = list(input = transform_glob()),
        validate = list(input = validate_file(extensions = ".bam")))
    expect_equal(basename(e$input), "x.bam")
})

test_that("transform_range() expands numeric ranges", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        e = new.env()
        argitect("chr=s@", "Chromosomes.", envir = e, argv_str = argv,
            transform = list(chr = transform_range()))
        e$chr
    }

    expect_equal(spec("--chr 1-3 X"), c("1", "2", "3", "X"))
    expect_equal(spec("--chr chr5-chr7"), c("chr5", "chr6", "chr7"))
    expect_equal(spec("--chr chr1-3"), c("chr1", "chr2", "chr3"))
    # names that are not numeric ranges are untouched
    expect_equal(spec("--chr X chrM HLA-A chrUn_gl000220"),
                 c("X", "chrM", "HLA-A", "chrUn_gl000220"))
    expect_equal(spec("--chr 1-3 1-3"), c("1", "2", "3"))
    expect_equal(spec("--chr 3-1"), c("3", "2", "1"))
})

test_that("transform is checked for its form", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    expect_error(argitect("a=s", "A.", envir = new.env(), argv_str = "--a x",
        transform = list(nope = transform_glob())), "not an argument")
    expect_error(argitect("a=s", "A.", envir = new.env(), argv_str = "--a x",
        transform = list(a = 1)), "should be a function")

    # a hand-written transform gets (name, value) and returns the new value
    e = new.env()
    argitect("a=s", "A.", envir = e, argv_str = "--a x",
        transform = list(a = function(name, value) toupper(value)))
    expect_equal(e$a, "X")
})

test_that("@export shows the transformed values", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    out = capture.output(argitect("chr=s@", "Chromosomes.", envir = new.env(),
        argv_str = "--chr 1-2 X @export_json=stdout",
        transform = list(chr = transform_range())))
    txt = paste(out, collapse = "\n")
    expect_match(txt, "\"1\"", fixed = TRUE)
    expect_match(txt, "\"2\"", fixed = TRUE)
    expect_false(grepl("1-2", txt, fixed = TRUE))
})

test_that("text transforms", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv, tr) {
        e = new.env()
        argitect("x=s@", "X.", envir = e, argv_str = argv,
            transform = list(x = tr))
        e$x
    }

    expect_equal(spec("--x aa bb", transform_upper()), c("AA", "BB"))
    expect_equal(spec("--x AA BB", transform_lower()), c("aa", "bb"))
    expect_equal(spec("--x a1 b2", transform_replace("[0-9]", "")), c("a", "b"))
    expect_equal(spec("--x c a b", transform_sort()), c("a", "b", "c"))
    expect_equal(spec("--x a a b", transform_unique()), c("a", "b"))
})

test_that("transform_normalize_path()", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    d = tempfile("argitect_norm_")
    dir.create(d)
    e = new.env()
    argitect("x=s?", "X.", envir = e, argv_str = paste("--x", d),
        transform = list(x = transform_normalize_path()))
    expect_true(grepl("^/", e$x))
})

test_that("transform_chr_sort() sorts chromosomes in genomic order", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(v) {
        e = new.env()
        argitect("chr=s@", "Chromosomes.", envir = e,
            argv_str = paste("--chr", paste(v, collapse = " ")),
            transform = list(chr = transform_chr_sort()))
        e$chr
    }

    expect_equal(spec(c("10", "2", "1", "X", "Y", "MT")), c("1", "2", "10", "X", "Y", "MT"))
    expect_equal(spec(c("chr10", "chr2", "chr1", "chrX", "chrM")), c("chr1", "chr2", "chr10", "chrX", "chrM"))
    expect_equal(spec(c("chrUn_gl000220", "1", "chrM", "X")), c("1", "X", "chrM", "chrUn_gl000220"))
})

test_that("a numeric range becomes an integer vector", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(s, argv, transform = list()) {
        e = new.env()
        argitect(s, "Foo.", envir = e, argv_str = argv, transform = transform)
        e$foo
    }

    expect_equal(spec("foo=i@", "--foo 1-10"), 1:10)
    expect_equal(spec("foo=i@", "--foo 10-1"), 10:1)
    expect_equal(spec("foo=i@", "--foo 01-10"), 1:10)
    expect_equal(spec("foo=i@", "--foo 1-3 7 9-10"), c(1L, 2L, 3L, 7L, 9L, 10L))
    expect_equal(spec("foo=f@", "--foo 1-3"), c(1, 2, 3))
    expect_equal(spec("foo=i#{}", "1-3"), 1:3)

    # the transform is not needed for a numeric vector, but it does not hurt
    expect_equal(spec("foo=i@", "--foo 1-10", list(foo = transform_range())), 1:10)

    # a character vector is still handled by transform_range()
    expect_equal(spec("foo=s@", "--foo 1-3", list(foo = transform_range())),
        c("1", "2", "3"))
    expect_equal(spec("foo=s@", "--foo 1-3"), "1-3")

    # a scalar cannot hold a range
    expect_error(spec("foo=i", "--foo 1-3"), "not a valid integer")
})

test_that("several transforms can be chained for one option", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(transform, argv = "--foo '  Ab  '") {
        e = new.env()
        argitect("foo=s@", "Foo.", envir = e, argv_str = argv, transform = transform)
        e$foo
    }

    # transform_compose() chains in the order given
    expect_equal(spec(list(foo = transform_compose(transform_trim(),
        transform_lower()))), "ab")
    expect_equal(spec(list(foo = transform_compose(transform_trim(),
        transform_upper()))), "AB")

    # the order matters
    prefix = function(name, value) paste0("X-", value)
    expect_equal(spec(list(foo = transform_compose(transform_lower(), prefix)), "--foo A"),
        "X-a")
    expect_equal(spec(list(foo = transform_compose(prefix, transform_lower())), "--foo A"),
        "x-a")

    # repeated entries with the same name are applied in order too
    expect_equal(spec(list(foo = transform_trim(), foo = transform_upper())), "AB")

    # only functions are accepted
    expect_error(transform_compose(transform_trim(), 1), "takes transform functions")
})

test_that("the chromosome prefix of transform_range() can be changed", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    f = transform_range()
    expect_equal(f("x", "chr1-3"), c("chr1", "chr2", "chr3"))
    expect_equal(f("x", "CHR1-CHR3"), c("CHR1", "CHR2", "CHR3"))
    expect_equal(f("x", "1-3"), c("1", "2", "3"))

    # another prefix
    f2 = transform_range(prefix = "chrom")
    expect_equal(f2("x", "chrom1-3"), c("chrom1", "chrom2", "chrom3"))
    expect_equal(f2("x", "chr1-3"), "chr1-3")

    # no prefix at all
    f3 = transform_range(prefix = "")
    expect_equal(f3("x", "1-3"), c("1", "2", "3"))
    expect_equal(f3("x", "chr1-3"), "chr1-3")
})

test_that("the chromosome prefix of transform_chr_sort() can be changed", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    expect_equal(transform_chr_sort()("x", c("chr10", "chrX", "chr3", "chr2")),
        c("chr2", "chr3", "chr10", "chrX"))
    expect_equal(transform_chr_sort(prefix = "CHR")("x",
        c("CHR10", "CHRX", "CHR3", "CHR2")), c("CHR2", "CHR3", "CHR10", "CHRX"))
    expect_equal(transform_chr_sort(prefix = "chrom")("x",
        c("chrom10", "chrom3", "chrom2")), c("chrom2", "chrom3", "chrom10"))
})

test_that("transform_add_prefix() adds the prefix only when it is missing", {
    run = function(argv, transform) {
        e = new.env()
        argitect("x=s@", "X.", envir = e, argv_str = argv,
            transform = list(x = transform))
        e$x
    }

    # every value gets the prefix
    expect_equal(run("--x 1 2 3", transform_add_prefix("chr")),
        c("chr1", "chr2", "chr3"))

    # values that already start with it are kept
    expect_equal(run("--x chr1 chr2 3", transform_add_prefix("chr")),
        c("chr1", "chr2", "chr3"))

    # the check is case-sensitive by default
    expect_equal(run("--x CHR1 chr2", transform_add_prefix("chr")),
        c("chrCHR1", "chr2"))

    # case-insensitive on request: the prefix is normalised to the one given
    expect_equal(run("--x CHR1 chr2 3", transform_add_prefix("chr", ignore.case = TRUE)),
        c("chr1", "chr2", "chr3"))
    expect_equal(run("--x Sample_1 sample_2", transform_add_prefix("sample_", ignore.case = TRUE)),
        c("sample_1", "sample_2"))

    # a scalar and a longer prefix
    e = new.env()
    argitect("x=s", "X.", envir = e, argv_str = "--x 7",
        transform = list(x = transform_add_prefix("sample_")))
    expect_identical(e$x, "sample_7")

    # a value that is exactly the prefix is kept
    expect_equal(run("--x chr", transform_add_prefix("chr")), "chr")

    # a not-given optional argument stays NULL
    e = new.env()
    argitect("x=s@?", "X.", envir = e, argv_str = "",
        transform = list(x = transform_add_prefix("chr")))
    expect_null(e$x)
})
