spec = function(argv, envir = new.env(), directive = "@env") {
    argv = trimws(paste(argv, directive))
    argitect("min_count=i?", "Min count.", "threads=i?", "Threads.",
        "tag=s@?", "Tags.", "verbose!?", "Verbose.",
        envir = envir, argv_str = argv)
    envir
}

test_that("the environment is only read with the @env directive", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    Sys.setenv(ARGITECT_MIN_COUNT = "5")
    on.exit(Sys.unsetenv("ARGITECT_MIN_COUNT"), add = TRUE)

    # without the directive the environment is ignored
    e = spec("", directive = "")
    expect_null(e$min_count)

    e = spec("")
    expect_equal(e$min_count, 5L)
})

test_that("ARGITECT_<NAME> fills arguments not given on the command line", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    Sys.setenv(ARGITECT_MIN_COUNT = "5", ARGITECT_THREADS = "8")
    on.exit(Sys.unsetenv(c("ARGITECT_MIN_COUNT", "ARGITECT_THREADS")), add = TRUE)

    e = spec("")
    expect_equal(e$min_count, 5L)
    expect_equal(e$threads, 8L)

    # the command line wins, and @env can follow other arguments
    e = spec("--min-count 3")
    expect_equal(e$min_count, 3L)

    # an empty variable is ignored
    Sys.setenv(ARGITECT_THREADS = "")
    e = spec("")
    expect_null(e$threads)
})

test_that("the environment lookup ignores case", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    Sys.setenv(argitect_min_count = "7")
    on.exit(Sys.unsetenv("argitect_min_count"), add = TRUE)

    e = spec("")
    expect_equal(e$min_count, 7L)
})

test_that("environment values are parsed like command-line values", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    Sys.setenv(ARGITECT_TAG = "a,b,c", ARGITECT_VERBOSE = "yes")
    on.exit(Sys.unsetenv(c("ARGITECT_TAG", "ARGITECT_VERBOSE")), add = TRUE)

    e = spec("")
    expect_equal(e$tag, c("a", "b", "c"))
    expect_true(e$verbose)

    Sys.setenv(ARGITECT_VERBOSE = "0")
    expect_false(spec("")$verbose)

    Sys.setenv(ARGITECT_VERBOSE = "maybe")
    expect_error(spec(""), "should be TRUE or FALSE")
})

test_that("a configuration file replaces the environment", {
    skip_if_not_installed("jsonlite")

    old = options(cli.num_colors = 1); on.exit(options(old))
    Sys.setenv(ARGITECT_MIN_COUNT = "99", ARGITECT_THREADS = "8")
    on.exit(Sys.unsetenv(c("ARGITECT_MIN_COUNT", "ARGITECT_THREADS")), add = TRUE)

    cfg = tempfile(fileext = ".json")
    writeLines('{"min_count": 3}', cfg)

    e = spec(paste0("@import_json=", cfg))
    expect_equal(e$min_count, 3L)
    expect_null(e$threads)
})

test_that("environment values go through transforms and validators", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    Sys.setenv(ARGITECT_TAG = "b,a,a")
    on.exit(Sys.unsetenv("ARGITECT_TAG"), add = TRUE)

    e = new.env()
    argitect("tag=s@?", "Tags.", envir = e, argv_str = "@env",
        transform = list(tag = transform_unique()),
        validate = list(tag = validate_enum(c("a", "b"))))
    expect_equal(e$tag, c("b", "a"))
})

test_that("env_prefix can be changed with the option or with @env=", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    old_opt = argitect_options("env_prefix")
    on.exit(argitect_options("env_prefix" = old_opt), add = TRUE)

    Sys.setenv(MYAPP_MIN_COUNT = "9", ARGITECT_MIN_COUNT = "1")
    on.exit(Sys.unsetenv(c("MYAPP_MIN_COUNT", "ARGITECT_MIN_COUNT")), add = TRUE)

    # the prefix of the call
    e = spec("", directive = "@env=MYAPP_")
    expect_equal(e$min_count, 9L)

    # the default prefix of the call is still ARGITECT_
    e = spec("")
    expect_equal(e$min_count, 1L)

    # the option sets the prefix of a bare @env
    argitect_options("env_prefix" = "MYAPP_")
    e = spec("")
    expect_equal(e$min_count, 9L)

    # the error message uses the prefix
    Sys.setenv(MYAPP_VERBOSE = "maybe")
    on.exit(Sys.unsetenv("MYAPP_VERBOSE"), add = TRUE)
    expect_error(spec(""), "MYAPP_VERBOSE")
})

test_that("environment values cover named vectors and hashes", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    Sys.setenv(ARGITECT_COORD = "x=1,y=2", ARGITECT_ARG = "foo=1;bar=1.5",
               ARGITECT_PARAM = "a=1,b=2")
    on.exit(Sys.unsetenv(c("ARGITECT_COORD", "ARGITECT_ARG", "ARGITECT_PARAM")), add = TRUE)

    e = new.env()
    argitect("coord=i@{x,y}", "Coord.", "arg=i%{foo=i, bar=f}", "Arg.",
        "param=s%", "Param.", envir = e, argv_str = "@env")
    expect_equal(e$coord, c(x = 1L, y = 2L))
    expect_equal(e$arg, list(foo = 1L, bar = 1.5))
    expect_equal(e$param, list(a = "1", b = "2"))
})

test_that("positional arguments are taken from the environment by name", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    Sys.setenv(ARGITECT_FILES = "a.txt,b.txt", ARGITECT_PAIR = "1,2")
    on.exit(Sys.unsetenv(c("ARGITECT_FILES", "ARGITECT_PAIR")), add = TRUE)

    e = new.env()
    argitect("files=s#{}", "Files.", "pair=s#{a,b}", "Pair.", envir = e, argv_str = "@env")
    expect_equal(e$files, c("a.txt", "b.txt"))
    # the values of a fixed-key positional argument are given in key order
    expect_equal(e$pair, c(a = "1", b = "2"))

    # a value on the command line still wins
    e = new.env()
    argitect("files=s#{}", "Files.", envir = e, argv_str = "c.txt @env")
    expect_equal(e$files, "c.txt")
})
