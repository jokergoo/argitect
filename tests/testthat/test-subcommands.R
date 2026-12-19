# Sub-command dispatch tests

make_sub_scripts = function(dir) {
    dir.create(dir, showWarnings = FALSE, recursive = TRUE)
    writeLines(c(
        'argitect("x=i", "X value.", "verbose!", "V.")',
        'cat("CMD1 x=", x, " verbose=", verbose, "\n", sep = "")'
    ), file.path(dir, "cmd1.R"))
    writeLines(c(
        'argitect("y=s", "Y value.")',
        'cat("CMD2 y=", y, "\n", sep = "")'
    ), file.path(dir, "cmd2.R"))
    invisible(dir)
}

test_that("sub_commands dispatches to the correct script", {
    d = tempfile("argitect_sub_")
    make_sub_scripts(d)

    spec = c(file.path(d, "cmd1.R"), "First command",
             file.path(d, "cmd2.R"), "Second command")

    out = capture.output(sub_commands(spec, argv_str = "cmd1 --x 5 --verbose"))
    expect_true(any(grepl("CMD1 x=5 verbose=TRUE", out, fixed = TRUE)))

    out = capture.output(sub_commands(spec, argv_str = "cmd2 --y hello"))
    expect_true(any(grepl("CMD2 y=hello", out, fixed = TRUE)))
})

test_that("sub_commands prints help when no command is given", {
    d = tempfile("argitect_sub_")
    make_sub_scripts(d)

    spec = c(file.path(d, "cmd1.R"), "First command",
             file.path(d, "cmd2.R"), "Second command")

    out = capture.output(sub_commands(spec, argv_str = ""))
    expect_true(any(grepl("Usage:", out)))
    expect_true(any(grepl("cmd1", out)))
})

test_that("sub_commands reports unknown command", {
    d = tempfile("argitect_sub_")
    make_sub_scripts(d)

    spec = c(file.path(d, "cmd1.R"), "First command",
             file.path(d, "cmd2.R"), "Second command")

    expect_error(sub_commands(spec, argv_str = "nope"), "wrong command")
})


test_that("a sub-command script stops quietly after --help", {
    d = tempfile("argitect_sub_help_")
    dir.create(d, showWarnings = FALSE, recursive = TRUE)
    writeLines(c(
        'library(argitect)',
        'argitect("foo=i", "Set value for foo.")',
        'cat("AFTER_HELP", "\n")'),
        file.path(d, "cmd1.R"))
    writeLines('argitect("y=s", "Y.")', file.path(d, "cmd2.R"))

    old = options(cli.num_colors = 1); on.exit(options(old))
    out = capture.output(sub_commands(
        c(file.path(d, "cmd1.R"), "First cmd",
          file.path(d, "cmd2.R"), "Second cmd"), argv_str = "cmd1 --help"))

    # help is printed, but the rest of the sub-script never runs
    expect_true(any(grepl("Set value for foo", out)))
    expect_false(any(grepl("AFTER_HELP", out)))
})


test_that("sub_commands supports --help and --version", {
    d = tempfile("argitect_sub_hv_")
    dir.create(d, showWarnings = FALSE, recursive = TRUE)
    writeLines('argitect("x=i", "X.")', file.path(d, "cmd1.R"))
    writeLines('argitect("y=s", "Y.")', file.path(d, "cmd2.R"))
    spec = c(file.path(d, "cmd1.R"), "First cmd", file.path(d, "cmd2.R"), "Second cmd")

    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)

    # --help is identical to giving no argument
    out0 = strip(capture.output(sub_commands(spec, argv_str = "")))
    outh = strip(capture.output(sub_commands(spec, argv_str = "--help")))
    expect_identical(out0, outh)
    expect_true(any(grepl("Commands:", outh)))

    # --version prints VERSION from the calling environment
    VERSION = "9.8.7"
    outv = capture.output(sub_commands(spec, argv_str = "--version"))
    expect_identical(outv[1], paste0("9.8.7, under R ", as.character(getRversion())))

    # -h and -v aliases work too
    outh2 = strip(capture.output(sub_commands(spec, argv_str = "-h")))
    expect_identical(out0, outh2)
    outv2 = capture.output(sub_commands(spec, argv_str = "-v"))
    expect_identical(outv2[1], paste0("9.8.7, under R ", as.character(getRversion())))
})


test_that("sub_commands supports triple-form section markers", {
    d = tempfile("argitect_sub_sec1_")
    make_sub_scripts(d)
    spec = c("----", "----", "Section one",
             "cmd1", file.path(d, "cmd1.R"), "First command",
             "----", "----", "Section two",
             "cmd2", file.path(d, "cmd2.R"), "Second command")

    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)
    out = strip(capture.output(sub_commands(spec, argv_str = "")))

    expected = c(
        "Usage: Rscript foo.R [options] [command] [options for commands]",
        "       Rscript foo.R [command] [options for commands] [-- [options]]",
        "",
        "To avoid loading user and site profiles, run with `Rscript --vanilla foo.R`.",
        "Options:",
        "  --help, -h",
        "    Print help message and exit.",
        "  --version, -v",
        "    Print version information and exit.",
        "",
        "Section one",
        "  cmd1    First command",
        "",
        "Section two",
        "  cmd2    Second command",
        "",
        "Directives:",
        "  @wrapper[=file]      Write a shell wrapper script.",
        "",
        "Type `Rscript foo.R @wrapper=main` to write a shell wrapper script."
    )
    expect_identical(out, expected)
})


test_that("sub_commands supports pair-form section markers", {
    d = tempfile("argitect_sub_sec2_")
    make_sub_scripts(d)
    spec = c("----", "Section one",
             file.path(d, "cmd1.R"), "First command",
             "----", "Section two",
             file.path(d, "cmd2.R"), "Second command")

    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)
    out = strip(capture.output(sub_commands(spec, argv_str = "")))

    expected = c(
        "Usage: Rscript foo.R [options] [command] [options for commands]",
        "       Rscript foo.R [command] [options for commands] [-- [options]]",
        "",
        "To avoid loading user and site profiles, run with `Rscript --vanilla foo.R`.",
        "Options:",
        "  --help, -h",
        "    Print help message and exit.",
        "  --version, -v",
        "    Print version information and exit.",
        "",
        "Section one",
        "  cmd1    First command",
        "",
        "Section two",
        "  cmd2    Second command",
        "",
        "Directives:",
        "  @wrapper[=file]      Write a shell wrapper script.",
        "",
        "Type `Rscript foo.R @wrapper=main` to write a shell wrapper script."
    )
    expect_identical(out, expected)
})


test_that("triple-form section markers need existing scripts", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)
    d = tempfile("argitect_sub_sec3_")
    make_sub_scripts(d)

    out = strip(capture.output(sub_commands(
        "----", "----", "This is section1",
        "cmd1", file.path(d, "cmd1.R"), "First desc",
        "----", "----", "This is section2",
        "cmd2", file.path(d, "cmd2.R"), "Second desc",
        argv_str = "")))
    expect_true(any(grepl("^This is section1$", out)))
    expect_true(any(grepl("^This is section2$", out)))
    expect_true(any(grepl("^  cmd1 +First desc$", out)))
    expect_true(any(grepl("^  cmd2 +Second desc$", out)))

    # missing scripts raise an error
    expect_error(sub_commands(
        "----", "----", "This is section1",
        "sub1", "sub1.R", "First desc",
        "----", "----", "This is section2",
        "sub2", "sub2.R", "Second desc",
        argv_str = ""), "do not exist")
})


test_that("6-element vectors choose pairs vs triples by R-script paths", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)
    d = tempfile("argitect_sub_6el_")
    dir.create(d, showWarnings = FALSE, recursive = TRUE)
    writeLines('cat("a\\n")', file.path(d, "a.R"))
    writeLines('cat("b\\n")', file.path(d, "b.R"))

    # triples: (command, script, description)
    out = strip(capture.output(sub_commands(
        "sub1", file.path(d, "a.R"), "First desc",
        "sub2", file.path(d, "b.R"), "Second desc",
        argv_str = "")))
    expect_true(any(grepl("^  sub1 +First desc$", out)))
    expect_true(any(grepl("^  sub2 +Second desc$", out)))

    # pairs: (script, description)
    out2 = strip(capture.output(sub_commands(
        file.path(d, "a.R"), "desc a",
        file.path(d, "b.R"), "desc b",
        argv_str = "")))
    expect_true(any(grepl("^  a +desc a$", out2)))
    expect_true(any(grepl("^  b +desc b$", out2)))
})


test_that("6-element vectors with non-.R scripts fall back on command names", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)
    d = tempfile("argitect_sub_nonr_")
    dir.create(d, showWarnings = FALSE, recursive = TRUE)
    writeLines('cat("a\\n")', file.path(d, "run1"))
    writeLines('cat("b\\n")', file.path(d, "run2"))

    out = strip(capture.output(sub_commands(
        "sub1", file.path(d, "run1"), "long description with spaces here",
        "sub2", file.path(d, "run2"), "another long description here",
        argv_str = "")))

    expect_true(any(grepl("^  sub1 +long description with spaces here$", out)))
    expect_true(any(grepl("^  sub2 +another long description here$", out)))
})


test_that("missing sub-command scripts raise an error", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    expect_error(sub_commands(
        "sub1", "sub1.R", "First desc",
        "sub2", "sub2.R", "Second desc",
        argv_str = ""), "do not exist")

    d = tempfile("argitect_sub_exists_")
    dir.create(d, showWarnings = FALSE, recursive = TRUE)
    writeLines('cat("a\\n")', file.path(d, "a.R"))
    writeLines('cat("b\\n")', file.path(d, "b.R"))
    expect_error(capture.output(sub_commands(
        file.path(d, "a.R"), "desc a",
        file.path(d, "b.R"), "desc b",
        argv_str = "")), NA)
})


test_that("sub_commands supports templates with glue interpolation", {
    d = tempfile("argitect_sub_tmpl_")
    dir.create(d, showWarnings = FALSE, recursive = TRUE)
    writeLines('cat("c1\\n")', file.path(d, "sub1.R"))
    writeLines('cat("c2\\n")', file.path(d, "sub2.R"))

    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)

    tmpl = paste0(
        "Head.\n",
        "\n",
        "Usage: Rscript main.R [command] [options]\n",
        "\n",
        "{{ cli_h2('Section 1') }}\n",
        "  <sub1=", file.path(d, "sub1.R"), "> First description.\n",
        "\n",
        "Section 2\n",
        "  <sub2=", file.path(d, "sub2.R"), "> Second description.\n",
        "\n",
        "Foot.\n")
    out = strip(capture.output(sub_commands(tmpl)))

    expect_true(any(grepl("Head", out)))
    expect_true(any(grepl("Section 1", out)))
    expect_true(any(grepl("^  sub1 +First description\\.$", out)))
    expect_true(any(grepl("Section 2", out)))
    expect_true(any(grepl("^  sub2 +Second description\\.$", out)))
    expect_true(any(grepl("Foot", out)))

    # no raw glue expression should leak through
    expect_false(any(grepl("\\{\\{", out)))
})


test_that("sub_commands template errors about missing scripts", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    tmpl = paste0("Usage: Rscript main.R [command] [options]\n",
        "\n", "  <sub1=sub1.R> First description.\n")
    expect_error(sub_commands(tmpl), "do not exist")
})


test_that("sub_commands template evaluates glue before parsing tags", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)

    tmpl = paste0(
        "Usage: Rscript main.R [command] [options]\n",
        "\n",
        "  <sub1={{ system.file('extdata', 'sub1.R', package = 'argitect') }}> Sub1 desc.\n")
    out = strip(capture.output(sub_commands(tmpl)))

    expect_true(any(grepl("^  sub1 +Sub1 desc\\.$", out)))
    expect_false(any(grepl("\\{\\{", out)))
})


test_that("wrong-command error is not double-prefixed", {
    d = tempfile("argitect_sub_err_")
    dir.create(d, showWarnings = FALSE, recursive = TRUE)
    writeLines('cat("a\\n")', file.path(d, "a.R"))
    err = tryCatch(sub_commands(c(file.path(d, "a.R"), "A"), argv_str = "nope"),
        error = function(e) conditionMessage(e))
    expect_match(err, "wrong command")
    expect_false(grepl("^Error:", err))
})


test_that("sub_commands handles '=' in script paths", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)

    d = file.path(tempdir(), "argitect=sub dir")
    make_sub_scripts(d)

    out = strip(capture.output(sub_commands(paste0(
        "Usage: Rscript main.R [command]\n\n",
        "  <one=", file.path(d, "cmd1.R"), "> First cmd.\n",
        "  <two=", file.path(d, "cmd2.R"), "> Second cmd.\n"), argv_str = "")))
    expect_true(any(grepl("^  one +First cmd\\.$", out)))
    expect_true(any(grepl("^  two +Second cmd\\.$", out)))

    out = strip(capture.output(sub_commands(paste0(
        "Usage: Rscript main.R [command]\n\n",
        "  <one=", file.path(d, "cmd1.R"), "> First cmd.\n",
        "  <two=", file.path(d, "cmd2.R"), "> Second cmd.\n"), argv_str = "one --x 7")))
    expect_true(any(grepl("CMD1 x=7", out, fixed = TRUE)))
})


test_that("section titles can be in the second or third position", {
    old = options(cli.num_colors = 1); on.exit(options(old))
    strip = function(x) sub("[ \t]+$", "", x)

    d = tempfile("argitect_sub_sec_")
    make_sub_scripts(d)

    # title in the third position: (----, ----, title)
    spec3 = list(
        "----", "----", "Section one",
        "cmd1", file.path(d, "cmd1.R"), "First cmd.",
        "----", "----", "Section two",
        "cmd2", file.path(d, "cmd2.R"), "Second cmd.")
    out = strip(capture.output(do.call(sub_commands, c(spec3, list(argv_str = "")))))
    expect_true(any(out == "Section one"))
    expect_true(any(out == "Section two"))
    expect_false(any(out == "cmd1"))

    # title in the second position: (----, title, ----)
    spec2 = list(
        "----", "Section one", "----",
        "cmd1", file.path(d, "cmd1.R"), "First cmd.",
        "----", "Section two", "----",
        "cmd2", file.path(d, "cmd2.R"), "Second cmd.")
    out = strip(capture.output(do.call(sub_commands, c(spec2, list(argv_str = "")))))
    expect_true(any(out == "Section one"))
    expect_true(any(out == "Section two"))
    expect_false(any(out == "cmd1"))

    # both forms give the same output
    expect_identical(
        strip(capture.output(do.call(sub_commands, c(spec3, list(argv_str = ""))))),
        strip(capture.output(do.call(sub_commands, c(spec2, list(argv_str = ""))))))
})

test_that("sub_commands() accepts parent-level options and hooks", {
    d = tempfile("sc"); dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    sub = file.path(d, "sub.R")
    writeLines(c(
        'library(argitect)',
        'argitect("x=i", "X value.")',
        'cat("x=", x, "\n", sep = "")'
    ), sub)

    seen = list()
    out = capture.output(sub_commands(sub, "Run.",
        argv_str = "--config c.yml --verbose sub --x 7",
        options = c("config=s?", "Config.", "verbose!", "Verbose."),
        before = function(values) {
            seen$before <<- values
            cat("before config=", values$config, " verbose=", values$verbose, "\n", sep = "")
        },
        after = function(values) {
            seen$after <<- values
            cat("after\n")
        }))

    # the hooks see the parent options
    expect_equal(seen$before$config, "c.yml")
    expect_true(seen$before$verbose)
    expect_equal(seen$after$config, "c.yml")
    expect_true(any(grepl("^before config=c.yml verbose=TRUE$", out)))
    expect_true(any(grepl("^after$", out)))

    # the sub-script only gets the tokens after the command
    expect_true(any(grepl("^x=7$", out)))

    # without parent options the defaults are used (a fresh environment, since
    # the values of the first call were exported to the caller)
    seen2 = NULL
    out = local({
        capture.output(sub_commands(sub, "Run.",
            argv_str = "sub --x 3",
            options = c("config=s?", "Config.", "verbose!", "Verbose."),
            before = function(values) { seen2 <<- values
                cat("config=", format(values$config), "\n", sep = "") }))
    })
    expect_null(seen2$config)
    expect_false(seen2$verbose)
    expect_true(any(grepl("^config=NULL$", out)))

    # only scalar options are allowed
    expect_error(sub_commands(sub, "Run.", options = c("x=i@", "X.")),
        "Only a scalar option")
    expect_error(sub_commands(sub, "Run.", options = c("x=s@", "X.")),
        "Only a scalar option")

    # a mandatory parent option is checked (in a fresh environment, since the
    # exported values of the earlier calls would serve as defaults)
    local({
        expect_error(capture.output(sub_commands(sub, "Run.", argv_str = "sub --x 1",
            options = c("config=s", "Config."))), "mandatory")
    })
})

test_that("the parent help follows help_style", {
    d = tempfile("sc"); dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    sub = file.path(d, "sub.R")
    writeLines("library(argitect)", sub)

    old = argitect_options("help_style")
    on.exit(argitect_options("help_style" = old), add = TRUE)

    opts = c("config=s?",
        "Configuration file for the parent script, with a description long enough to wrap in the two-column style.")
    on.exit(options(cli.num_colors = 1), add = TRUE)

    argitect_options("help_style" = "one-column")
    out1 = capture.output(sub_commands(sub, "Run.", argv_str = "--help", options = opts))

    argitect_options("help_style" = "two-column")
    out2 = capture.output(sub_commands(sub, "Run.", argv_str = "--help", options = opts))

    # one-column: the description goes on the next line
    i = grep("^  --config", out1)
    expect_length(i, 1)
    expect_false(grepl("Configuration", out1[i]))

    # two-column: the description starts on the option line
    j = grep("^  --config", out2)
    expect_length(j, 1)
    expect_true(grepl("Configuration", out2[j]))
    expect_true(any(grepl("optional", out2)))
})

test_that("a template can render the help message of the parent script", {
    d = tempfile("sc"); dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    sub = file.path(d, "sub.R")
    writeLines("library(argitect)", sub)
    on.exit(options(cli.num_colors = 1), add = TRUE)

    opts = c("config=s?", "Config.", "verbose!", "Verbose.")

    # a template mixes sub-command markers "<name=script>" and option markers
    # "<.opt spec>", so both can be laid out freely
    tpl = paste0("
A tiny pipeline runner.

Usage: Rscript main.R [options] [command]

Options:
  <.opt config=s?>   Configuration file.
  <.opt verbose!>    Print messages.

Available commands:
  <run=", sub, ">  First command.

Generated for {{ 1 + 1 }} styles.
")
    out = capture.output(sub_commands(tpl, options = opts))
    out = sub("\\s+$", "", out)

    expect_true(any(out == "A tiny pipeline runner."))
    expect_true(any(grepl("^Usage: Rscript ", out)))
    # the option markers expand to the usual option line, aligned in a section
    expect_true(any(grepl("^  --config, -c character +Configuration file\\.$", out)))
    expect_true(any(grepl("^  --verbose, --no-verbose +Print messages\\.$", out)))
    expect_true(any(grepl("^  run +First command\\.$", out)))
    expect_true(any(out == "Generated for 2 styles."))

    # "<.options>" inserts the whole parent-option block, in the help_style style
    old = argitect_options("help_style")
    on.exit(argitect_options("help_style" = old), add = TRUE)
    argitect_options("help_style" = "two-column")
    out2 = capture.output(sub_commands(paste0("Options:\n<.options>\n\n  <run=", sub,
        ">  First."), options = c("config=s?", "Config.")))
    i = grep("^  --config", out2)
    expect_length(i, 1)
    expect_true(grepl("Config", out2[i]))

    # an option marker declares the option when `options` does not
    out_n = capture.output(sub_commands(paste0("<.opt nope=i>  Nope.\n  <run=", sub, ">  First."),
        options = opts))
    expect_true(any(grepl("^  --nope", out_n)))

    # a spec written without the "<.opt ...>" wrapper is reported
    expect_error(sub_commands("<arg=i>  An option.", options = opts),
        "An option of the parent script")

    # without a template the standard help message is printed
    out3 = capture.output(sub_commands(sub, "First command.", options = opts))
    expect_true(any(grepl("^Commands:$", out3)))
    expect_false(any(grepl("A tiny pipeline runner", out3)))
})

test_that("a template accepts the explicit <.sub ...> marker", {
    d = tempfile("sc"); dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    sub = file.path(d, "sub.R")
    writeLines(c('library(argitect)', 'argitect("x=i", "X.")',
                 'cat("x=", x, "\n", sep = "")'), sub)
    on.exit(options(cli.num_colors = 1), add = TRUE)

    tpl = paste0("Usage: Rscript main.R [options] [command]

Options:
  <.opt config=s?>  Config.

Commands:
  <sub=", sub, ">  First command.
  <.sub run=", sub, ">  Second command.")

    out = capture.output(sub_commands(tpl, options = c("config=s?", "Config.")))
    expect_true(any(grepl("^  sub +First command\\.$", out)))
    expect_true(any(grepl("^  run +Second command\\.$", out)))

    # a sub-command declared with <.sub ...> can be dispatched
    out2 = capture.output(sub_commands(paste0("<.sub run=", sub, ">  Run.\n"),
        argv_str = "--config c.yml run --x 5", options = c("config=s?", "Config.")))
    expect_true(any(grepl("^x=5$", out2)))
})

test_that("the sub-command template markers follow a custom template_tag", {
    d = tempfile("sc"); dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    sub = file.path(d, "sub.R")
    writeLines("library(argitect)", sub)
    on.exit(options(cli.num_colors = 1), add = TRUE)

    old = argitect_options("template_tag")
    on.exit(argitect_options("template_tag" = old), add = TRUE)
    argitect_options("template_tag" = "<<CODE>>")

    tpl = paste0("Usage: Rscript main.R [options] [command]

<<.opt config=s?>>  Config.

Commands:
<<sub=", sub, ">>       First.
<<.sub run=", sub, ">>  Second.")

    out = capture.output(sub_commands(tpl, options = c("config=s?", "Config.")))
    expect_true(any(grepl("^  --config, -c character +Config\\.$", out)))
    expect_true(any(grepl("^  sub +First\\.$", out)))
    expect_true(any(grepl("^  run +Second\\.$", out)))
})

test_that("master options can be given after the terminator", {
    d = tempfile("sc"); dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    sub = file.path(d, "sub.R")
    writeLines(c('library(argitect)', 'argitect("x=i", "X.")',
                 'cat("x=", x, "\n", sep = "")'), sub)
    on.exit(options(cli.num_colors = 1), add = TRUE)

    run = function(argv_str) {
        seen = NULL
        out = capture.output(sub_commands("run", sub, "Run.", argv_str = argv_str,
            options = c("config=s?", "Config.", "verbose!", "Verbose."),
            before = function(values) seen <<- values))
        list(out = out, seen = seen)
    }

    # before the command
    r = run("--config c.yml --verbose run --x 7")
    expect_equal(r$seen$config, "c.yml")
    expect_true(r$seen$verbose)
    expect_true(any(grepl("^x=7$", r$out)))

    # after the terminator, at the end of the command line
    r = run("run --x 7 -- --config c.yml --verbose")
    expect_equal(r$seen$config, "c.yml")
    expect_true(r$seen$verbose)
    expect_true(any(grepl("^x=7$", r$out)))

    # nothing after the terminator
    r = run("run --x 7 --")
    expect_null(r$seen$config)
    expect_false(r$seen$verbose)
    expect_true(any(grepl("^x=7$", r$out)))

    # the usage line shows both positions
    r = run("--help")
    expect_match(r$out[1], "^Usage: Rscript foo.R \\[options\\] \\[command\\] \\[options for commands\\]$")
    expect_match(r$out[2], "^ +Rscript foo.R \\[command\\] \\[options for commands\\] \\[-- \\[options\\]\\]$")

    # the usage line is always the two-line form, and the parent options always
    # include --help and --version
    out2 = capture.output(sub_commands("run", sub, "Run.", argv_str = "--help"))
    expect_match(out2[1], "^Usage: Rscript foo.R \\[options\\] \\[command\\] \\[options for commands\\]$")
    expect_match(out2[2], "^ +Rscript foo.R \\[command\\] \\[options for commands\\] \\[-- \\[options\\]\\]$")
    expect_true(any(grepl("^  --help, -h", out2)))
    expect_true(any(grepl("^  --version, -v", out2)))
})

test_that("the parent script always has -h and -v, and counting options work", {
    d = tempfile("sc"); dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    sub = file.path(d, "sub.R")
    writeLines("library(argitect)", sub)
    on.exit(options(cli.num_colors = 1), add = TRUE)

    run = function(argv_str, opts = c("verbose+", "Verbose.")) {
        seen = NULL
        out = capture.output(sub_commands("run", sub, "Run.", argv_str = argv_str,
            options = opts, before = function(values) seen <<- values))
        list(out = out, seen = seen)
    }

    # a counting option is a scalar, so it is accepted in `options`
    r = run("--verbose run")
    expect_equal(r$seen$verbose, 1L)
    r = run("--verbose --verbose run")
    expect_equal(r$seen$verbose, 2L)
    r = run("--verbose=3 run")
    expect_equal(r$seen$verbose, 3L)
    r = run("--verbose 3 run")
    expect_equal(r$seen$verbose, 3L)

    # "-v" belongs to "version" whatever the other options are called, so it
    # prints the version instead of counting
    r = run("-v run")
    expect_null(r$seen)
    expect_true(any(grepl("under R ", r$out)))

    # and "-h" is the help
    r = run("-h run")
    expect_null(r$seen)
    expect_true(any(grepl("^Usage: Rscript ", r$out)))

    # the help message shows the two short names
    r = run("--help")
    expect_true(any(grepl("^  --help, -h$", r$out)))
    expect_true(any(grepl("^  --version, -v$", r$out)))
})

test_that("parent options can be declared in the help template alone", {
    d = tempfile("sc"); dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    sub = file.path(d, "sub.R")
    writeLines(c('library(argitect)', 'cat("  [sub] ran\n")'), sub)
    on.exit(options(cli.num_colors = 1), add = TRUE)

    tpl = paste0("Usage: Rscript main.R [options] [command]

Options:
  <.opt config=s?>   Configuration file for the parent script.
  <.opt verbose!>    Print messages from the parent script.

Commands:
  <.sub run=", sub, ">  Run it.")

    # no `options` argument is needed
    out = capture.output(sub_commands(tpl))
    expect_true(any(grepl("^  --config, -c character +Configuration file", out)))
    expect_true(any(grepl("^  --verbose, --no-verbose +Print messages", out)))

    # and the options are parsed
    seen = NULL
    out = capture.output(sub_commands(tpl, argv_str = "--config c.yml --verbose run",
        before = function(values) seen <<- values))
    expect_equal(seen$config, "c.yml")
    expect_true(seen$verbose)
    expect_true(any(grepl("^  \\[sub\\] ran$", out)))

    # a template option that is also given in `options` is not duplicated (the
    # text of the template line is what is printed)
    out2 = capture.output(sub_commands(tpl,
        options = c("config=s?", "From the options argument.")))
    expect_equal(sum(grepl("^  --config", out2)), 1)
    expect_true(any(grepl("Configuration file for the parent script", out2)))
})

test_that("sub-scripts are also found relative to the main script", {
    d = tempfile("sc"); dir.create(d)
    subdir = file.path(d, "sub"); dir.create(subdir)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)

    writeLines(c('library(argitect)', 'cat("sub ran\n")'), file.path(subdir, "plain.R"))
    writeLines(c('library(argitect)',
                 'sub_commands("plain.R", "Plain command.")'),
               file.path(subdir, "main.R"))

    # "plain.R" is not in the working directory here, but next to main.R: both
    # the validation and the dispatch have to fall back to the script directory
    old = setwd(d); on.exit(setwd(old), add = TRUE)
    expect_true(file.exists(file.path(subdir, "plain.R")))
    expect_false(file.exists("plain.R"))

    out = suppressWarnings(system2(rscript_bin(),
        paste(shQuote(file.path(subdir, "main.R")), "plain"),
        stdout = TRUE, stderr = TRUE))
    expect_true(any(grepl("^sub ran$", out)))
})
