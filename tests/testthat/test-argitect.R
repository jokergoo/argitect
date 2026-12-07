# Core parsing tests for argitect

test_that("scalar options parse in various forms", {
    e = new.env()
    argitect("number=i", "Number.", "cutoff=f", "Cutoff.", envir = e,
        argv_str = "--number 4 --cutoff 0.01")
    expect_equal(e$number, 4L)
    expect_equal(e$cutoff, 0.01)

    e = new.env()
    argitect("number=i", "N.", envir = e, argv_str = "--number=7")
    expect_equal(e$number, 7L)

    e = new.env()
    argitect("number=i", "N.", envir = e, argv_str = "-n 5")
    expect_equal(e$number, 5L)

    e = new.env()
    argitect("number=i", "N.", envir = e, argv_str = "-n5")
    expect_equal(e$number, 5L)
})

test_that("logical options work with negation", {
    e = new.env()
    argitect("verbose!", "V.", envir = e, argv_str = "--verbose")
    expect_true(e$verbose)

    e = new.env()
    argitect("verbose!", "V.", envir = e, argv_str = "--no-verbose")
    expect_false(e$verbose)

    e = new.env()
    argitect("verbose!", "V.", envir = e, argv_str = "--noverbose")
    expect_false(e$verbose)

    e = new.env()
    suppressWarnings(
        argitect("verbose", "V.", envir = e, argv_str = "--verbose"))
    expect_true(e$verbose)
})

test_that("array and hash options accumulate", {
    e = new.env()
    argitect("tag=i@", "T.", envir = e, argv_str = "--tag 1 2 3")
    expect_equal(e$tag, c(1L, 2L, 3L))

    e = new.env()
    argitect("tag=i@", "T.", envir = e, argv_str = "--tag 1 --tag 2")
    expect_equal(e$tag, c(1L, 2L))

    e = new.env()
    argitect("param=s%", "P.", envir = e, argv_str = "--param foo=a bar=b")
    expect_equal(e$param, list(foo = "a", bar = "b"))
})

test_that("positional arguments are captured", {
    e = new.env()
    argitect("input=s#", "Input.", "verbose!", "V.", envir = e,
        argv_str = "data.txt --verbose")
    expect_equal(e$input, "data.txt")
    expect_true(e$verbose)

    e = new.env()
    argitect("files=s#{}", "Files.", envir = e, argv_str = "a.txt b.txt c.txt")
    expect_equal(e$files, c("a.txt", "b.txt", "c.txt"))
})

test_that("positional and option arguments can be mixed in any order", {
    # options are parsed first; remaining non-option tokens become positionals
    e = new.env()
    argitect("input=s#", "Input.", "verbose!", "V.", "number=i", "N.", envir = e,
        argv_str = "--verbose data.txt --number 5")
    expect_equal(e$input, "data.txt")
    expect_true(e$verbose)
    expect_equal(e$number, 5L)

    e = new.env()
    argitect("input=s#", "Input.", "verbose!", "V.", envir = e,
        argv_str = "data.txt --verbose")
    expect_equal(e$input, "data.txt")
    expect_true(e$verbose)

    # unexpected positional arguments (no matching # spec) error
    e = new.env()
    expect_error(argitect("verbose!", "V.", envir = e, argv_str = "stray.txt"),
        "Unexpected positional")
})

test_that("hash sub-arguments are parsed", {
    e = new.env()
    argitect("arg=%{foo=i, bar=f}", "A.", envir = e, argv_str = "--arg foo=1 bar=1.5")
    expect_equal(e$arg$foo, 1L)
    expect_equal(e$arg$bar, 1.5)

    e = new.env()
    argitect("arg=%{foo=i@, bar=f@}", "A.", envir = e,
        argv_str = "--arg foo=1 foo=2 bar=1.5")
    expect_equal(e$arg$foo, c(1L, 2L))
    expect_equal(e$arg$bar, 1.5)

    e = new.env()
    argitect("arg=%{foo=i#, bar=s#}", "A.", envir = e, argv_str = "--arg 1 a")
    expect_equal(e$arg$foo, 1L)
    expect_equal(e$arg$bar, "a")
})

test_that("prefix matching and bundling work", {
    e = new.env()
    argitect("number=i", "N.", envir = e, argv_str = "--num 5")
    expect_equal(e$number, 5L)

    e = new.env()
    argitect("alpha!", "A.", "beta!", "B.", "gamma!", "G.", envir = e, argv_str = "-abg")
    expect_true(e$alpha && e$beta && e$gamma)
})

test_that("partial matching from the first character works", {
    # unique prefix -> --num, -num (distractor "nothing" shares only "n")
    e = new.env()
    argitect("number=i", "N.", "nothing!", "No.", envir = e, argv_str = "--num 5")
    expect_equal(e$number, 5L)

    e = new.env()
    argitect("number=i", "N.", "nothing!", "No.", envir = e, argv_str = "-num 6")
    expect_equal(e$number, 6L)

    # unique first letter -> -n and --n
    e = new.env()
    argitect("number=i", "N.", "count!", "C.", envir = e, argv_str = "-n 7")
    expect_equal(e$number, 7L)

    e = new.env()
    argitect("number=i", "N.", "count!", "C.", envir = e, argv_str = "--n 8")
    expect_equal(e$number, 8L)

    # ambiguous prefix / letter -> error
    e = new.env()
    expect_error(argitect("number=i", "N.", "nothing!", "No.", envir = e,
        argv_str = "--n 9"), "ambiguous")
    expect_error(argitect("number=i", "N.", "nothing!", "No.", envir = e,
        argv_str = "-n 9"), "ambiguous")
})

test_that('"-" is treated as a value (standard input)', {
    e = new.env()
    argitect("input=s#", "I.", envir = e, argv_str = "-")
    expect_equal(e$input, "-")

    e = new.env()
    argitect("input=s", "I.", envir = e, argv_str = "--input -")
    expect_equal(e$input, "-")
})
test_that("mandatory and type validation", {
    e = new.env()
    expect_error(argitect("number=i", "N.", envir = e, argv_str = ""), "mandatory")

    e = new.env()
    expect_error(argitect("tag=i", "T.", envir = e, argv_str = "--tag 0.1"), "integer")

    e = new.env()
    expect_error(argitect("tag=f", "T.", envir = e, argv_str = "--tag abc"), "number")

    e = new.env()
    expect_error(argitect("tag=i@{2,4}", "T.", envir = e, argv_str = "--tag 1"), "Insufficient")
})

test_that("defaults are detected from the environment", {
    e = new.env(); e$cutoff = 0.05
    argitect("number=i", "N.", "cutoff=f", "C.", envir = e, argv_str = "--number 4")
    expect_equal(e$number, 4L)
    expect_equal(e$cutoff, 0.05)
})

test_that("mode{...} without a type character is rejected", {
    for(s in c("arg=i{2,4}", "arg=i{2}", "arg=i{,2}", "arg=i{2,}", "arg=i{foo, bar}")) {
        expect_error(argitect:::parse_spec(s), info = paste("should error:", s))
    }
})

test_that("integer mode i accepts extended integer notation", {
    e = new.env()
    argitect("tag=i", "T.", envir = e, argv_str = "--tag 0b001001")
    expect_equal(e$tag, 9L)

    e = new.env()
    argitect("tag=i", "T.", envir = e, argv_str = "--tag 0xaf2")
    expect_equal(e$tag, 2802L)

    # octal (0-prefixed)
    e = new.env()
    argitect("tag=i", "T.", envir = e, argv_str = "--tag 0123")
    expect_equal(e$tag, 83L)

    # plain decimal still works
    e = new.env()
    argitect("tag=i", "T.", envir = e, argv_str = "--tag 123")
    expect_equal(e$tag, 123L)

    # the o mode no longer exists
    expect_error(argitect:::parse_spec("tag=o"), "Wrong specification")
})


test_that("argument aliases support long and short forms", {
    # foo|bar=i: --foo / --bar / -f / -b all set the variable foo
    cases = list(
        c("--foo 1", 1L),
        c("--bar 2", 2L),
        c("-f 3", 3L),
        c("-b 4", 4L)
    )
    for(cs in cases) {
        e = new.env()
        argitect("foo|bar=i", "F.", envir = e, argv_str = cs[1])
        expect_equal(e$foo, as.integer(cs[2]), info = cs[1])
    }

    # -b is ambiguous when another argument also starts with b
    e = new.env()
    expect_error(argitect("foo|bar=i", "F.", "baz=i", "Z.", envir = e,
        argv_str = "-b 5"), "ambiguous")
})


test_that("negative numeric values are parsed as values, not options", {
    # scalar integer / numeric
    e = new.env()
    argitect("count=i", "C.", envir = e, argv_str = "--count -1")
    expect_equal(e$count, -1L)

    e = new.env()
    argitect("x=f", "X.", envir = e, argv_str = "--x -1.5")
    expect_equal(e$x, -1.5)

    # array values
    e = new.env()
    argitect("tag=i@", "T.", envir = e, argv_str = "--tag -1 2 -3")
    expect_equal(e$tag, c(-1L, 2L, -3L))

    # positional arguments
    e = new.env()
    argitect("v=i#", "V.", envir = e, argv_str = "-5")
    expect_equal(e$v, -5L)

    # scientific notation
    e = new.env()
    argitect("x=f", "X.", envir = e, argv_str = "--x -1e-3")
    expect_equal(e$x, -0.001)
})


test_that("auto short flags do not collide with explicit single-letter aliases", {
    # "a" is an explicit alias of option_a, so "abc" must not auto-claim "-a"
    e = new.env()
    argitect("option_a|a!", "A", "option_b|b!", "B", "abc!", "abs",
        envir = e, argv_str = "-a")
    expect_true(e$option_a)
    expect_false(e$abc)

    # --abc and its unique prefix --ab still reach abc
    e = new.env()
    argitect("option_a|a!", "A", "option_b|b!", "B", "abc!", "abs",
        envir = e, argv_str = "--abc")
    expect_true(e$abc)

    e = new.env()
    argitect("option_a|a!", "A", "option_b|b!", "B", "abc!", "abs",
        envir = e, argv_str = "--ab")
    expect_true(e$abc)

    # the help message does not list -a for abc
    e = new.env()
    old = options(cli.num_colors = 1); on.exit(options(old))
    out = capture.output(argitect("option_a|a!", "A", "option_b|b!", "B", "abc!", "abs",
        envir = e, argv_str = "--help"))
    out = sub("[ \t]+$", "", out)
    expect_true(any(out == "  --option-a, -a, --no-option-a"))
    expect_true(any(out == "  --abc, --no-abc"))
})


test_that("duplicated argument names or aliases are rejected", {
    # same first name
    expect_error(argitect("foo!", "", "foo!", "", envir = new.env(), argv_str = ""),
        "Duplicated argument name or alias")

    # an alias of one argument equals the name of another
    expect_error(argitect("bar|foo!", "", "foo!", "", envir = new.env(), argv_str = ""),
        "Duplicated argument name or alias")

    # same alias on two arguments
    expect_error(argitect("a|x!", "", "b|x!", "", envir = new.env(), argv_str = ""),
        "Duplicated argument name or alias")

    # distinct names still work
    e = new.env()
    argitect("foo!", "", "bar!", "", envir = e, argv_str = "--foo")
    expect_true(e$foo)
    expect_false(e$bar)
})


test_that("user-defined help and version replace the auto-generated ones", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    out = capture.output(argitect("number=i", "N.", "help!", "My own help.",
        envir = new.env(), argv_str = "--help"))
    expect_true(any(grepl("My own help", out)))
    expect_equal(sum(grepl("My own help", out)), 1)

    # "help" as an alias of another option is still a duplicate
    expect_error(argitect("foo|help!", "", envir = new.env(), argv_str = ""), "Duplicated")

    # version uses the `version` variable first, then `VERSION`
    e = new.env(); e$version = "1.2.3"
    out = capture.output(argitect("version!", "V.", envir = e, argv_str = "--version"))
    expect_true(any(grepl("1.2.3", out)))

    e = new.env(); e$VERSION = "9.9.9"
    out = capture.output(argitect("version!", "V.", envir = e, argv_str = "--version"))
    expect_true(any(grepl("9.9.9", out)))

    e = new.env(); e$version = "1.2.3"; e$VERSION = "9.9.9"
    out = capture.output(argitect("version!", "V.", envir = e, argv_str = "--version"))
    expect_true(any(grepl("1.2.3", out)))
})

test_that("conversion errors name the argument and are not double-prefixed", {
    err = tryCatch(argitect("foo=i", "", argv_str = "--foo a"),
        error = function(e) conditionMessage(e))
    expect_match(err, "for option 'foo'")
    expect_false(grepl("^Error:", err))
    expect_false(grepl("Error: Error", err))

    err = tryCatch(argitect("arg=%{foo=i, bar=f}", "", argv_str = "--arg foo=x bar=1.5"),
        error = function(e) conditionMessage(e))
    expect_match(err, "for option 'arg foo'")

    err = tryCatch(argitect("tag=i@", "", argv_str = "--tag 1 x"),
        error = function(e) conditionMessage(e))
    expect_match(err, "for option 'tag'")
})


test_that("config option controls bundling and ignore_case", {
    on.exit(argitect_options(RESET = TRUE), add = TRUE)

    # bundling is the default: -abg is -a -b -g
    e = new.env()
    argitect("alpha!", "A.", "beta!", "B.", "gamma!", "G.", envir = e, argv_str = "-abg")
    expect_true(e$alpha)
    expect_true(e$beta)
    expect_true(e$gamma)

    # no_bundling disables bundling
    argitect_options("config" = "no_bundling")
    e = new.env()
    expect_error(argitect("alpha!", "A.", "beta!", "B.", envir = e, argv_str = "-ab"),
        "Unknown option")

    # ignore_case matches names case-insensitively
    argitect_options("config" = "ignore_case")
    e = new.env()
    argitect("foo=i", "F.", envir = e, argv_str = "--FOO 5")
    expect_equal(e$foo, 5L)

    # no_ignore_case overrides ignore_case
    argitect_options("config" = c("ignore_case", "no_ignore_case"))
    e = new.env()
    expect_error(argitect("foo=i", "F.", envir = e, argv_str = "--FOO 5"), "Unknown option")
})


test_that("argitect_options is an alias of argitect_options", {
    expect_identical(argitect_options, argitect_options)

    on.exit(argitect_options(RESET = TRUE), add = TRUE)
    # a single number is expanded to (total, first-column)
    argitect_options("help_width" = 100)
    expect_equal(argitect_options("help_width"), c(100, 44))
    argitect_options("help_width" = 90)
    expect_equal(argitect_options("help_width"), c(90, 40))
})


test_that("a single '-' is a normal value, not an option name", {
    e = new.env()
    argitect("input=s#", "I.", envir = e, argv_str = "-")
    expect_equal(e$input, "-")

    e = new.env()
    argitect("a=s", "A.", envir = e, argv_str = "--a -")
    expect_equal(e$a, "-")

    e = new.env()
    argitect("a=s@", "A.", envir = e, argv_str = "--a - x")
    expect_equal(e$a, c("-", "x"))

    e = new.env()
    argitect("input=s#{}", "I.", envir = e, argv_str = "- x")
    expect_equal(e$input, c("-", "x"))
})


test_that("positional arguments support a fixed key set", {
    e = new.env()
    argitect("coord=i#{x,y}", "", envir = e, argv_str = "1 2")
    expect_equal(e$coord, c(x = 1L, y = 2L))

    e = new.env()
    expect_error(argitect("coord=i#{x,y}", "", envir = e, argv_str = "1"),
        "Insufficient")

    e = new.env()
    expect_error(argitect("coord=i#{x,y}", "", envir = e, argv_str = ""),
        "mandatory")

    # a named default is used when no token is given
    e = new.env(); e$coord = c(x = 7L, y = 8L)
    argitect("coord=i#{x,y}", "", envir = e, argv_str = "")
    expect_equal(e$coord, c(x = 7L, y = 8L))
})


test_that("multiple single-letter aliases are all accepted", {
    e = new.env()
    argitect("number|a|b|c=i", "N.", envir = e, argv_str = "-b 5")
    expect_equal(e$number, 5L)

    e = new.env()
    argitect("number|a|b|c=i", "N.", envir = e, argv_str = "-a 2")
    expect_equal(e$number, 2L)

    e = new.env()
    argitect("number|a|b|c=i", "N.", envir = e, argv_str = "--number 7")
    expect_equal(e$number, 7L)

    # the help message renders without error and lists every alias
    old = options(cli.num_colors = 1); on.exit(options(old))
    out = capture.output(argitect("number|a|b|c=i", "N.", envir = new.env(),
        argv_str = "--help"))
    expect_true(any(grepl("--number, -a, -b, -c", out)))
})


test_that("config has sensible defaults", {
    expect_equal(argitect_options("config"), c("bundling", "no_ignore_case"))

    # bundling is on
    e = new.env()
    argitect("alpha!", "A.", "beta!", "B.", envir = e, argv_str = "-ab")
    expect_true(e$alpha)
    expect_true(e$beta)

    # matching is case-sensitive by default
    e = new.env()
    expect_error(argitect("foo=i", "F.", envir = e, argv_str = "--FOO 5"),
        "Unknown option")
})


test_that("positional sub-arguments of a hash can be given by position", {
    run = function(spec, argv_str) {
        e = new.env()
        argitect(spec, "description", argv_str = argv_str, envir = e)
        e$arg
    }

    # scalar positional sub-arguments: names are optional, order is fixed
    expect_equal(run("arg=%{ foo=i#, bar=s# }", "--arg 1 a"), list(foo = 1L, bar = "a"))
    expect_error(run("arg=%{ foo=i#, bar=s# }", "--arg a 1"))
    expect_equal(run("arg=%{ foo=i#, bar=s# }", "--arg foo=1 bar=a"), list(foo = 1L, bar = "a"))

    # multi-value positional sub-arguments accept "a b c" and "a,b,c"
    expect_equal(run("arg=%{ foo=i#, bar=s#{} }", "--arg 1 a b c"),
        list(foo = 1L, bar = c("a", "b", "c")))
    expect_equal(run("arg=%{ foo=i#, bar=s#{} }", "--arg 1 a,b,c"),
        list(foo = 1L, bar = c("a", "b", "c")))
    expect_equal(run("arg=%{ foo=i#{}, bar=s# }", "--arg 1 2 3 a"),
        list(foo = 1:3, bar = "a"))
    expect_equal(run("arg=%{ foo=i#{}, bar=s# }", "--arg 1,2,3 a"),
        list(foo = 1:3, bar = "a"))
    expect_equal(run("arg=%{ foo=i#{}, bar=s#{} }", "--arg 1 2 3 a b c"),
        list(foo = 1:3, bar = c("a", "b", "c")))
    expect_equal(run("arg=%{ foo=i#{}, bar=s#{} }", "--arg 1,2,3 a,b,c"),
        list(foo = 1:3, bar = c("a", "b", "c")))

    # a vector ("@") sub-argument cannot be filled positionally, so it has to
    # be named explicitly
    expect_equal(run("arg=%{ foo=i@, bar=s#{} }", "--arg foo=1,2,3 a,b,c"),
        list(foo = 1:3, bar = c("a", "b", "c")))
    expect_equal(run("arg=%{ foo=i@, bar=s#{} }", "--arg foo=1,2,3 a b c"),
        list(foo = 1:3, bar = c("a", "b", "c")))
    expect_error(run("arg=%{ foo=i@, bar=s#{} }", "--arg 1 2 3 a b c"))
})


test_that("unknown options suggest a close match", {
    e = new.env()
    expect_error(argitect("number=i", "N.", envir = e, argv_str = "--nmuber 5"),
        "Did you mean '--number'")

    # no suggestion when nothing is close
    e = new.env()
    expect_error(argitect("number=i", "N.", envir = e, argv_str = "--zzzzzz 5"),
        "Unknown option")
})

test_that("options can be read from a JSON or YAML config file", {
    skip_if_not_installed("jsonlite")
    skip_if_not_installed("yaml")

    d = tempfile("argitect_cfg_")
    dir.create(d, showWarnings = FALSE, recursive = TRUE)

    spec = function(...) argitect("number=i", "N.", "verbose!", "V.", "tag=s@", "T.", ...)

    json = file.path(d, "conf.json")
    writeLines('{"number": 5, "verbose": true, "tag": ["a", "b"]}', json)
    e = new.env()
    spec(envir = e, argv_str = paste0("@import_json=", json))
    expect_equal(e$number, 5L)
    expect_true(e$verbose)
    expect_equal(e$tag, c("a", "b"))

    yaml_file = file.path(d, "conf.yaml")
    writeLines(c("number: 7", "verbose: false", "tag: [x, yy, z]"), yaml_file)
    e = new.env()
    spec(envir = e, argv_str = paste0("@import_yaml=", yaml_file))
    expect_equal(e$number, 7L)
    expect_false(e$verbose)
    expect_equal(e$tag, c("x", "yy", "z"))

    # the command line overrides the values of the configuration file, while
    # what it does not give still comes from the file
    e = new.env()
    spec(envir = e, argv_str = paste(paste0("@import_json=", json), "--number 3 --tag z"))
    expect_equal(e$number, 3L)
    expect_equal(e$tag, "z")
    expect_equal(e$verbose, TRUE)

    # unknown keys are reported
    bad = file.path(d, "bad.json")
    writeLines('{"nope": 1}', bad)
    e = new.env()
    expect_error(spec(envir = e, argv_str = paste0("@import_json=", bad)), "Unknown key")
})

test_that("fixed-key vectors and hashes can be read from a config file", {
    skip_if_not_installed("jsonlite")
    skip_if_not_installed("yaml")

    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        e = new.env()
        argitect("coord=i@{x,y}", "Coord.", "param=i%?", "Param.",
            envir = e, argv_str = argv)
        e
    }

    # an object of name=value pairs
    f = tempfile(fileext = ".json")
    writeLines('{"coord": {"x": 1, "y": 2}, "param": {"a": 1, "b": 2}}', f)
    e = spec(paste0("@import_json=", f))
    expect_equal(e$coord, c(x = 1L, y = 2L))
    expect_equal(e$param, list(a = 1L, b = 2L))

    # a list of "name=value" strings
    f = tempfile(fileext = ".json")
    writeLines('{"coord": ["x=1", "y=2"]}', f)
    e = spec(paste0("@import_json=", f))
    expect_equal(e$coord, c(x = 1L, y = 2L))

    # a YAML mapping (note the quoted key, because an unquoted y is a boolean)
    f = tempfile(fileext = ".yaml")
    writeLines(c("coord:", "  x: 1", "  \"y\": 2"), f)
    e = spec(paste0("@import_yaml=", f))
    expect_equal(e$coord, c(x = 1L, y = 2L))
})

test_that("deprecated option names share the specification of the new one", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    # only "input" is declared; "inp" is given in `deprecated` only
    spec = function(argv) {
        e = new.env()
        w = character(0)
        r = withCallingHandlers(
            tryCatch(argitect("input=s?", "Input.",
                    envir = e, argv_str = argv, deprecated = list(inp = "input")),
                error = function(err) conditionMessage(err)),
            warning = function(x) { w <<- c(w, conditionMessage(x)); invokeRestart("muffleWarning") })
        list(e = e, warn = w, err = r)
    }

    # "--inp" is accepted as "--input", with a warning, and it is not exported
    r = spec("--inp a.txt")
    expect_equal(r$e$input, "a.txt")
    expect_match(paste(r$warn, collapse = " "), "deprecated")
    expect_false(exists("inp", envir = r$e, inherits = FALSE))

    r = spec("--inp=a.txt")
    expect_equal(r$e$input, "a.txt")

    # the new option wins, and no warning is emitted when only it is used
    r = spec("--inp a.txt --input b.txt")
    expect_equal(r$e$input, "b.txt")
    r = spec("--input b.txt")
    expect_length(r$warn, 0)

    # a single-letter deprecated name works as a short option
    e = new.env()
    expect_warning(argitect("input=s?", "Input.", envir = e, argv_str = "-i a.txt",
        deprecated = list(i = "input")), "deprecated")
    expect_equal(e$input, "a.txt")

    # it does not appear in the help message
    out = capture.output(argitect("input=s?", "Input.", envir = new.env(),
        argv_str = "--help", deprecated = list(inp = "input")))
    expect_true(any(grepl("--input", out, fixed = TRUE)))
    expect_false(any(grepl("--inp ", out, fixed = TRUE)))

    # the replacement has to be an argument, and the old name must not be one
    expect_error(argitect("a=s?", "A.", envir = new.env(), argv_str = "",
        deprecated = list(nope = "not_an_arg")), "not an argument")
    expect_error(argitect("a=s?", "A.", "b=s?", "B.", envir = new.env(), argv_str = "",
        deprecated = list(b = "a")), "also declared")
})

test_that("--version prints the script version and the version of R", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    rver = as.character(getRversion())

    e = new.env(); e$version = "1.0.0"
    out = capture.output(argitect("version!", "V.", envir = e, argv_str = "--version"))
    expect_equal(out, paste0("1.0.0, under R ", rver))

    # VERSION is used when `version` is not defined
    e = new.env(); e$VERSION = "9.8.7"
    out = capture.output(argitect("version!", "V.", envir = e, argv_str = "--version"))
    expect_equal(out, paste0("9.8.7, under R ", rver))

    # nothing defined in the script
    out = capture.output(argitect("version!", "V.", envir = new.env(), argv_str = "--version"))
    expect_equal(out, paste0("No version found in the script, under R ", rver))

    # the version of argitect is not part of the output
    expect_false(grepl("argitect", out, fixed = TRUE))
})

test_that("everything after -- is left to the script", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    # options after "--" are not parsed
    e = new.env()
    argitect("n=i?", "N.", envir = e, argv_str = "--n 3 -- --a --b")
    expect_equal(e$n, 3L)
    expect_null(e$a)

    # and they are not assigned to positional arguments either
    e = new.env()
    argitect("files=s#?", "Files.", envir = e, argv_str = "a -- b")
    expect_equal(e$files, "a")

    # "--" as the last token is a no-op
    e = new.env()
    argitect("n=i?", "N.", envir = e, argv_str = "--n 3 --")
    expect_equal(e$n, 3L)
})

test_that("the terminating token can be configured", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    old_opt = argitect_options("end_of_options")
    on.exit(argitect_options("end_of_options" = old_opt), add = TRUE)

    expect_equal(argitect_options("end_of_options"), "--")

    argitect_options("end_of_options" = "END")
    e = new.env()
    argitect("n=i?", "N.", envir = e, argv_str = "--n 3 END --a")
    expect_equal(e$n, 3L)
    # "--" is no longer special
    expect_error(argitect("n=i?", "N.", envir = new.env(),
        argv_str = "--n 3 -- --a"), "terminating token is 'END'")

    argitect_options("end_of_options" = "")
    expect_error(argitect("n=i?", "N.", envir = new.env(),
        argv_str = "--n 3 -- --a"), "terminator is disabled")
})

test_that("the ! and ? markers may be written on any name", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(s, argv) {
        e = new.env()
        argitect(s, "Verbose.", envir = e, argv_str = argv)
        e$verbose
    }

    # "!" before or after the alias
    expect_false(spec("verbose!", "--no-verbose"))
    expect_false(spec("verbose|v!", "--no-verbose"))
    expect_false(spec("verbose!|v", "--no-verbose"))
    expect_true(spec("verbose!|v", "-v"))

    # "+" before or after the alias
    expect_equal(spec("verbose+", "--verbose"), 1L)
    expect_equal(spec("verbose+|v", "-vv"), 2L)
    expect_equal(spec("verbose|v+", "-vv"), 2L)

    # a logical option always defaults to FALSE, so "?" is the same as "!"
    expect_false(spec("verbose?", ""))
    expect_false(spec("verbose=l?", ""))
    expect_true(spec("verbose=l?", "--verbose"))
    expect_false(spec("verbose?|v", "--no-verbose"))
    expect_true(spec("verbose?|v", "-v"))
})

test_that("option-level markers are written on the left of the equals sign", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(s, argv) {
        e = new.env()
        argitect(s, "D.", envir = e, argv_str = argv)
        e
    }

    # canonical: "?" and "+" go with the names
    expect_null(spec("arg?=s", "")$arg)
    expect_equal(spec("arg?=s", "--arg x")$arg, "x")
    expect_equal(spec("arg+=i", "--arg --arg --arg")$arg, 3L)
    expect_equal(spec("arg+=i", "-a3")$arg, 3L)
    expect_null(spec("vcf?=s#", "")$vcf)

    # internal compatibility: a trailing marker in the value part (not
    # documented, kept so that older scripts keep working)
    expect_null(spec("arg=s?", "")$arg)
    expect_equal(spec("arg=i+", "--arg --arg")$arg, 2L)

    # "!" belongs to the names, not to the value part
    expect_error(spec("arg=!", ""))
})

test_that("sub-arguments take the same markers as option names", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(s, argv) {
        e = new.env()
        argitect(s, "D.", envir = e, argv_str = argv)
        e
    }

    # "!" logical, default FALSE
    expect_equal(spec("arg=s%{name=s, verbose!}", "--arg name=x")$arg,
        list(name = "x", verbose = FALSE))
    expect_equal(spec("arg=s%{name=s, verbose!}", "--arg name=x verbose")$arg,
        list(name = "x", verbose = TRUE))
    expect_equal(spec("arg=s%{name=s, verbose!}", "--arg name=x no-verbose")$arg,
        list(name = "x", verbose = FALSE))

    # "?" optional
    expect_equal(spec("arg=s%{name=s, note?=s}", "--arg name=x")$arg,
        list(name = "x"))
    expect_equal(spec("arg=s%{name=s, note?=s}", "--arg name=x note=hi")$arg,
        list(name = "x", note = "hi"))

    # "+" counting
    expect_equal(spec("arg=s%{name=s, verbose+}", "--arg name=x")$arg,
        list(name = "x", verbose = 0L))
    expect_equal(spec("arg=s%{name=s, verbose+}", "--arg name=x verbose verbose")$arg,
        list(name = "x", verbose = 2L))
    expect_equal(spec("arg=s%{name=s, verbose+}", "--arg name=x verbose=3")$arg,
        list(name = "x", verbose = 3L))

    # complex types: "#" and "@" sub-arguments with a value range
    e = spec("arg=%{tag=s#{}, bar=i@{2,4}}", "--arg tag=a.txt,b.txt bar=1-3")
    expect_equal(e$arg, list(tag = c("a.txt", "b.txt"), bar = 1:3))
})

test_that("sub-argument names can be abbreviated and bundled", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(s, argv) {
        e = new.env()
        argitect(s, "D.", envir = e, argv_str = argv)
        e
    }

    # a closed key set accepts a unique prefix of a sub-argument name
    expect_equal(spec("arg=s%{name=s, verbose+}", "--arg nam=x")$arg,
        list(name = "x", verbose = 0L))
    expect_equal(spec("arg=s%{name=s, verbose+}", "--arg name=x verb")$arg,
        list(name = "x", verbose = 1L))
    expect_equal(spec("arg=s%{a|alpha=s, b=s}", "--arg alp=x b=y")$arg,
        list(a = "x", b = "y"))

    # an ambiguous prefix is reported
    expect_error(spec("arg=s%{nam=s, name=s}", "--arg na=x"), "ambiguous")

    # an unknown name gets a suggestion
    expect_error(spec("arg=s%{name=s, verbose+}", "--arg nme=x"), "Did you mean 'name'")
    expect_error(spec("arg=s%{name=s, verbose+}", "--arg name=x verbsoe"), "Did you mean 'verbose'")

    # one-letter names can be bundled, e.g. "vvv" for a counting sub-argument
    expect_equal(spec("arg=s%{name=s, verbose|v+}", "--arg name=x vvv")$arg,
        list(name = "x", verbose = 3L))
    expect_equal(spec("arg=s%{name=s, verbose|v+}", "--arg name=x vv")$arg,
        list(name = "x", verbose = 2L))

    # an open key set does not abbreviate (the token is a key of its own)
    expect_error(spec("arg=s%{name=s,}", "--arg nam=x"), "Missing value")
})

test_that("the values of a sub-argument are split on whitespace", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(s, argv) {
        e = new.env()
        argitect(s, "D.", envir = e, argv_str = argv)
        e
    }

    # "a b c" inside one quoted token becomes three values
    expect_equal(spec("arg=s%{tag=s@}", '--arg "tag=a b c"')$arg,
        list(tag = c("a", "b", "c")))
    expect_equal(spec("arg=s%{tag=i@}", '--arg "tag=1 2 3"')$arg,
        list(tag = 1:3))

    # a scalar sub-argument keeps the spaces
    expect_equal(spec("arg=s%{name=s}", '--arg "name=x y"')$arg,
        list(name = "x y"))

    # an exact count that does not match protects the whole value
    expect_equal(spec("arg=s%{tag=s@{1}}", '--arg "tag=a b c"')$arg,
        list(tag = "a b c"))

    # an explicit value separator also protects it
    e = new.env()
    argitect("arg=s%{tag=s@}", "D.", envir = e, argv_str = '--arg "tag=a b c"',
        value_sep = ";")
    expect_equal(e$arg, list(tag = "a b c"))

    # the top-level vectors are unchanged
    expect_equal(spec("tag=s@", '--tag "a b c"')$tag, "a b c")
})

test_that("integer and numeric options accept Inf and -Inf", {
    # Inf keeps the value as a double, an ordinary integer stays an integer
    e = new.env()
    argitect("x=i", "X.", envir = e, argv_str = "--x Inf")
    expect_equal(e$x, Inf)

    e = new.env()
    argitect("x=i", "X.", envir = e, argv_str = "--x -inf")
    expect_equal(e$x, -Inf)

    e = new.env()
    argitect("x=i", "X.", envir = e, argv_str = "--x 5")
    expect_identical(e$x, 5L)

    # any case, and the inline and numeric forms
    for(v in c("Inf", "inf", "INF", "iNf", "+Inf")) {
        e = new.env()
        argitect("x=f", "X.", envir = e, argv_str = paste("--x", v))
        expect_equal(e$x, Inf, info = v)
    }
    e = new.env()
    argitect("x=i", "X.", envir = e, argv_str = "--x=-Inf")
    expect_equal(e$x, -Inf)

    # in a vector, and inside a hash sub-argument
    e = new.env()
    argitect("x=i@", "X.", envir = e, argv_str = "--x 1 -Inf 3")
    expect_equal(e$x, c(1, -Inf, 3))

    e = new.env()
    argitect("arg=i%{tag=@}", "X.", envir = e, argv_str = "--arg tag=1,Inf")
    expect_equal(e$arg$tag, c(1, Inf))

    # from the environment and from a config file
    Sys.setenv(ARGITECT_X = "Inf")
    on.exit(Sys.unsetenv("ARGITECT_X"), add = TRUE)
    e = new.env()
    argitect("x=i", "X.", envir = e, argv_str = "@env")
    expect_equal(e$x, Inf)

    # a validity range still applies
    e = new.env()
    expect_error(argitect("x=i", "X.", envir = e, argv_str = "--x Infinity"),
        "not a valid integer")

    # Inf satisfies an unbounded upper limit, but not a finite one
    e = new.env()
    argitect("x=i", "X.", envir = e, argv_str = "--x Inf",
        validate = list(x = validate_range(c(1, Inf))))
    expect_equal(e$x, Inf)

    e = new.env()
    expect_error(argitect("x=i", "X.", envir = e, argv_str = "--x Inf",
        validate = list(x = validate_range(c(1, 10)))), "should be between")
})

test_that("-Inf is told apart from an option name", {
    # where a value is expected, -Inf is a value
    e = new.env()
    argitect("x=i", "X.", envir = e, argv_str = "--x -Inf")
    expect_equal(e$x, -Inf)

    e = new.env()
    argitect("x=s", "X.", envir = e, argv_str = "--x -Inf")
    expect_identical(e$x, "-Inf")

    e = new.env()
    argitect("tag=s@", "T.", envir = e, argv_str = "--tag a -Inf")
    expect_identical(e$tag, c("a", "-Inf"))

    # a numeric positional argument accepts it as a value
    e = new.env()
    argitect("p=i#", "P.", envir = e, argv_str = "-Inf")
    expect_equal(e$p, -Inf)

    # at the position of a new option it is an option name
    e = new.env()
    expect_error(argitect("x=i", "X.", envir = e, argv_str = "-Inf"),
        "Unknown option: '-Inf'")
    e = new.env()
    expect_error(argitect("p=s#", "P.", envir = e, argv_str = "-Inf"),
        "Unknown option: '-Inf'")

    # a bundle of one-letter names is still split
    e = new.env()
    argitect("a!", "A.", "b!", "B.", "c!", "C.", envir = e, argv_str = "-abc")
    expect_true(e$a); expect_true(e$b); expect_true(e$c)
})
