test_that("a counting option counts its occurrences", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        e = new.env()
        argitect("verbose+|v", "Verbosity.", envir = e, argv_str = argv)
        e$verbose
    }

    expect_equal(spec(""), 0L)
    expect_equal(spec("--verbose"), 1L)
    expect_equal(spec("-v"), 1L)
    expect_equal(spec("-vv"), 2L)
    expect_equal(spec("-vvv"), 3L)
    expect_equal(spec("-vv --verbose"), 3L)
})

test_that("a counting option also accepts an explicit number", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        e = new.env()
        argitect("verbose+|v", "Verbosity.", envir = e, argv_str = argv)
        e$verbose
    }

    expect_equal(spec("--verbose 2"), 2L)
    expect_equal(spec("--verbose=3"), 3L)
    expect_equal(spec("-v2"), 2L)
    expect_equal(spec("-v 4"), 4L)

    # -v0 and --no-verbose reset the count
    expect_equal(spec("-v0"), 0L)
    expect_equal(spec("--no-verbose"), 0L)
    expect_equal(spec("-vv --no-verbose"), 0L)
})

test_that("a counting option is shown in the help message", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    out = capture.output(argitect("verbose+|v", "Verbosity.", envir = new.env(),
        argv_str = "--help"))
    txt = paste(out, collapse = "\n")
    expect_match(txt, "[count]", fixed = TRUE)
    expect_match(txt, "--no-verbose", fixed = TRUE)
})

test_that("a counting option must have an integer mode", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    expect_error(argitect("verbose=s+", "V.", envir = new.env(), argv_str = ""),
        "integer mode")
})
