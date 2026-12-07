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

test_that("a configuration file and the environment cannot be combined", {
    skip_if_not_installed("jsonlite")

    old = options(cli.num_colors = 1); on.exit(options(old))
    Sys.setenv(ARGITECT_MIN_COUNT = "99")
    on.exit(Sys.unsetenv("ARGITECT_MIN_COUNT"), add = TRUE)

    cfg = tempfile(fileext = ".json")
    writeLines('{"min_count": 3}', cfg)

    # the two are alternative sources
    expect_error(spec(paste0("@import_json=", cfg)), "cannot be used at the same time")

    # the configuration file alone works and wins over the environment
    e = spec(paste0("@import_json=", cfg), directive = "")
    expect_equal(e$min_count, 3L)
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

test_that("the environment is not used as a default without @env", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    Sys.setenv(ARGITECT_FOO = "5")
    on.exit(Sys.unsetenv("ARGITECT_FOO"), add = TRUE)

    # "?" takes the default from the R calling environment only
    e = list2env(list(foo = 1))
    argitect("foo?=i", "Foo.", envir = e, argv_str = "")
    expect_equal(e$foo, 1)

    # the operating-system variable is ignored ...
    e = new.env()
    argitect("foo?=i", "Foo.", envir = e, argv_str = "")
    expect_null(e$foo)

    # ... unless @env is given
    e = new.env()
    argitect("foo?=i", "Foo.", envir = e, argv_str = "@env")
    expect_equal(e$foo, 5L)

    # and the command line always wins
    e = list2env(list(foo = 1))
    argitect("foo?=i", "Foo.", envir = e, argv_str = "--foo 9 @env")
    expect_equal(e$foo, 9L)
})

test_that("hash sub-arguments are written as key=value pairs in the environment", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    run = function(spec, value, nm = "ARGITECT_ARG") {
        do.call(Sys.setenv, setNames(list(value), nm))
        on.exit(Sys.unsetenv(nm), add = TRUE)
        e = new.env()
        argitect(spec, "D.", envir = e, argv_str = "@env")
        e[[gsub("[!+?]", "", sub("=.*", "", spec))]]
    }

    # pairs are separated by ";", "," or "|", and a value may itself be a list
    expect_equal(run("arg=i%{foo=i, bar=f}", "foo=1;bar=1.5"),
        list(foo = 1L, bar = 1.5))
    expect_equal(run("arg=i%{foo=i, bar=f}", "foo=1,bar=1.5"),
        list(foo = 1L, bar = 1.5))
    expect_equal(run("arg=%{tag=s@, x=i}", "tag=a,b;x=1"),
        list(tag = c("a", "b"), x = 1L))
    expect_equal(run("arg=%{tag=s@}", "tag=a,b,c"),
        list(tag = c("a", "b", "c")))

    # a logical or counting sub-argument is given by its bare name
    expect_equal(run("arg=s%{name=s, verbose!}", "name=x;verbose"),
        list(name = "x", verbose = TRUE))
    expect_equal(run("arg=s%{name=s, verbose!}", "name=x;no-verbose"),
        list(name = "x", verbose = FALSE))
    expect_equal(run("arg=s%{name=s, verbose+}", "name=x;verbose=3"),
        list(name = "x", verbose = 3L))

    # a fixed key set is written the same way
    expect_equal(run("coord=i@{x,y}", "x=1;y=2", nm = "ARGITECT_COORD"),
        c(x = 1L, y = 2L))

    # pairs may also be separated by whitespace
    expect_equal(run("arg=%{tag=s@, x=i}", "tag=a,b x=1"),
        list(tag = c("a", "b"), x = 1L))
    expect_equal(run("arg=i%{foo=i, bar=f}", "foo=1 bar=1.5"),
        list(foo = 1L, bar = 1.5))
    expect_equal(run("arg=s%{name=s, verbose!}", "name=x verbose"),
        list(name = "x", verbose = TRUE))

    # a space inside a value is kept when the parts are not all pairs
    expect_equal(run("arg=s%{name=s}", "name=x y"), list(name = "x y"))
    expect_equal(run("arg=s%{name=s, other=i}", "name=x y;other=1"),
        list(name = "x y", other = 1L))
})
