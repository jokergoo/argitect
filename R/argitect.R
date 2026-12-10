
# ============================================================
# argitect(): main entry point
# ============================================================

#' Parse command-line arguments
#'
#' A pure-R command-line argument parser that reimplements the functionality
#' of the Perl module `Getopt::Long` without any external dependency, and
#' additionally supports many new features.
#'
#' @param ... Argument specifications. They can be given as
#'   specification-description pairs, or a single
#'   text template. In a template an argument is marked as `<arg=i>` (the
#'   default) or explicitly as `<.opt arg=i>`; both are equivalent. The
#'   delimiters come from `argitect_options("template_tag")`. See Details and
#'   vignettes.
#' @param help_head Head of the help message shown by `--help`.
#' @param help_foot Foot of the help message shown by `--help`.
#' @param envir Environment where default values are looked up and parsed
#'   values are exported. A list is also accepted and coerced to an
#'   environment.
#' @param argv_str A string containing command-line arguments. It is split on
#'   whitespace, and single or double quotes group a value that contains spaces
#'   (`--input 'my file.txt'`). Only for testing purposes.
#' @param explain If `TRUE`, print an explanation of each argument
#'   specification (its format and simple examples) and return without
#'   parsing any command-line arguments.
#' @param help_style The style of the help message: `"one-column"` or
#'   `"two-column"`.
#' @param help_width The width of the help message. A vector of one or two
#'   numbers. The second number is only used by the two-column style. Defaults
#'   to `argitect_options("help_width")`.
#' @param transform A named list of transform functions, one per argument, that
#'   reformat a parsed value before it is validated and exported (for example a
#'   wildcard expanded to a file list). See the vignette **"Validate and transform 
#'   option values"** for details.
#' @param default A named list of default values, in addition to the variables
#'   of `envir`. A plain value is put into `envir` as if the variable had been
#'   defined before the call (`list(genome = "hg19")` is the same as
#'   `genome = "hg19"` in the calling environment), while a function is called with the effective
#'   values of all arguments (a named list, as for a validator) and its result
#'   becomes the value when the argument is not given on the command line, which
#'   makes a default depend on another option. Options with a function get no
#'   static default, so the help message labels them `[optional]`.
#' @param deprecated A named list of deprecated option names, in the form
#'   `list(old = "new")`. Only the new option is declared in the specification;
#'   the old name shares it. When `old` is given on the command line, a warning
#'   is emitted and the value is taken as `new`. The old name is not shown in
#'   the help message and never exported as a variable.
#' @param validate A named list of validator functions, one per argument, used
#'   to check the validity of a value (allowed values, existing files, mutual
#'   exclusion, ...). See the vignette **"Validate and transform option values"**
#'   for details.
#' @param value_sep The separator used to split multiple values inside a
#'   single `name=value` pair for a vector sub-argument. The default `"auto"`
#'   detects the separator among `","`, `";"`, `":"`, `"|"` and `"/"`
#'   (whitespace last) by picking the one that satisfies the type and count
#'   constraints. In a shell, `;`, `|`, and whitespace are
#'   metacharacters, so a value that uses one of them as the separator has to be
#'   quoted, e.g. `--arg tag=a,b 'count=1;2;3'`.
#'
#' @details
#' There are two kinds of arguments. A *switch* takes no value and is declared by
#' its names followed by a marker: `!` makes it a logical switch (negatable with
#' `--no-verbose`), `?` is the same as `!`, and `+` makes it a counting switch
#' (`-vvv` gives 3, `--no-verbose` resets it to 0). An option that takes a value
#' is declared as `names?mode[type]`: the markers `!`, `?` and `+` are written
#' with the names, on the left of the value part, so `?` makes the option
#' optional and `+` makes it counting. The value part consists of an optional
#' *mode* (`i` integer, `f` numeric, `s` character, `l` logical) and an optional
#' *type* (`$` scalar, `#` positional, `@` vector, `%` hash), optionally followed
#' by a bracketed range or sub-argument list. The `i` mode also accepts extended
#' integer notation: `0x`/`0X` hexadecimal, `0b`/`0B` binary, `0`/`0o`/`0O`
#' octal (e.g. `0123`), and decimal. A vector or a positional argument of a
#' numeric mode also expands a range: `--tag 1-3` gives `1, 2, 3`, `--tag -1-3`
#' gives `-1, 0, 1, 2, 3`, `--tag -1--3` gives `-1, -2, -3` and `--tag 5--2`
#' gives `5, 4, ..., -2` (both ends may be negative, and a range may run
#' downwards). Spaces around the hyphen are allowed as well, so `"-1 - 3"` and
#' `"4 - -1"` mean the same as `-1-3` and `4--1`, and one quoted value (or one
#' environment variable / configuration entry) may hold several items separated
#' by spaces: `--foo '-1-3 6 10-8'` gives `-1:3, 6, 10:8`. A range may also be
#' written with two or more dots, `1..4` or `-3..-1`, which is easier to read
#' than `-3--1` when both ends are negative (a single dot is not a range, so
#' `1.5` stays a number), or with a colon, `1:4` or `-3:-1`. Both numeric modes (`i` and `f`) accept
#' `Inf` and `-Inf` (in any case) as an unbounded limit; such a value is stored
#' as a double, so e.g. a maximum count can be set to `Inf` while other values
#' stay integers. A token such as `-Inf` is read as a value where a value is
#' expected, i.e. after an option that takes a value or for a positional
#' argument with a numeric mode, so `--x -Inf` and `--tag a -Inf` give the
#' value `-Inf`; at the position of a new option it is an option name, or a
#' bundle of one-letter names such as `-I -n -f`, so a bare `-Inf` is reported
#' as an unknown option.
#'
#' Examples are:
#'
#' - `"number=i"`: a single integer scalar.
#' - `"name=s"`: a single character scalar.
#' - `"length|size=i"`: an integer scalar with two names.
#' - `"tag=i@"`: an integer vector.
#' - `"tag=i@{2,}"`: an integer vector with at least two elements.
#' - `"param=s%"`: name=value pairs with character values.
#' - `"input=s#"`: one positional argument.
#' - `"files=s#{}"`: one or more positional arguments.
#' - `"coord=i#{x,y}"`: two positional values, named `x` and `y` in that order.
#' - `"verbose!"`: a logical option, negatable with `--no-verbose`.
#' - `"verbose|v+"`: a counting option, `-vvv` gives 3.
#' - `"vcf?=s"`: an optional character scalar.
#'
#' If a variable with the first name already exists in `envir` (and is not a
#' function), it is used as the default value and the option becomes optional;
#' the value is type checked against the specification. This looks at the R
#' calling environment (the `envir` argument), not at the operating-system
#' environment variables, which are only read when the `@env` directive is given.
#' The `?` marker only says that the option does not have to be given: an existing variable is
#' still used as the default, and when there is neither a variable nor a value
#' on the command line the variable is `NULL`.
#' Logical options always default to `FALSE` if it is not pre-set.
#' 
#' ## Defaults
#'
#' A variable that already exists in `envir` is used as the default value (see
#' above). `default = list(...)` sets such values for the caller: a plain value
#' is put into `envir` as if the variable had been defined before the call (so
#' `default = list(genome = "hg19")` has the same effect as `genome = "hg19"`
#' before the call, and it replaces a value that is already there), and it is
#' then handled like any other default, i.e. type-checked, shown as
#' `[default: ...]` in the help message and overridden by the command line.
#'
#' A function in that list is a *computed default*: it is called with the
#' effective values of all the arguments (an `"option_values"` list, like the
#' third argument of a validator, in which any name or alias of an argument can
#' be used) and its result is used when the option is not given on the command
#' line, so an option can default to a value derived from another one:
#'
#' ```r
#' argitect(
#'     "foo=s", "Foo.", "bar=s", "Bar.", "xxx?=s", "XXX.",
#'     default = list(
#'         foo = "a",
#'         xxx = function(values) {
#'             paste0(values[["foo"]], "-", values[["bar"]], "-xxx")
#'         }
#'     ),
#'     argv_str = "--bar b"
#' )
#' #> xxx is "a-b-xxx"
#' ```
#'
#' A value given on the command line (or by `@env`/`@import`) always wins over a
#' computed default, and an option with a computed default is labelled
#' `[optional]` in the help message.
#'
#' ## Arguments after the terminator
#'
#' Everything after `argitect_options("end_of_options")` (`"--"` by default) is
#' not parsed: it is exported to `envir` as `.argitect_rest`, a character vector that
#' holds those tokens (empty when the terminator is absent), so that a script
#' can pass them on to another program:
#'
#' ```r
#' argitect("input=s", "Input file.", argv_str = "--input a.txt -- b c")
#' #> input is "a.txt", .argitect_rest is c("b", "c")
#' ```
#'
#' Set `argitect_options("end_of_options")` to `""` to disable the terminator,
#' or to another string to use a different one. The `@` directives are read
#' before this check, so a directive written after the terminator still runs.
#'
#' ## help and version
#'
#' `--help` and `--version` are added automatically. Defining `help` or
#' `version` in the specification replaces the generated one. `--version`
#' prints the version of the script (the `version` variable in `envir`, then
#' `VERSION`) followed by the version of R it runs on.
#'
#' @return Invisibly, a list of the parsed argument objects. Parsed values are
#'   also exported to `envir` as variables named after the first specification
#'   name.
#'
#' @examples
#' argitect(
#'     "count=i", "Number of items.", 
#'     "verbose!", "Print messages.",
#'     argv_str = "--count 3 --verbose"
#' )
#' count
#' verbose
#'
#' @export
argitect = function(..., help_head = NULL, help_foot = NULL, 
    envir = parent.frame(), argv_str = NULL, explain = FALSE,
    help_style = argitect_options("help_style"),
    help_width = argitect_options("help_width"),
    value_sep = argitect_options("value_sep"), default = list(),
    validate = list(), transform = list(), deprecated = list()) {

    if(is.list(envir)) envir = as.environment(envir)

    # make local variables of the calling frame visible to "{{ ... }}"
    old_glue_envir = .argitect_ctx$glue_envir
    .argitect_ctx$glue_envir = parent.frame()
    on.exit({ .argitect_ctx$glue_envir = old_glue_envir }, add = TRUE)

    # per-call help width; the global default comes from argitect_options
    old_help_width = .argitect_ctx$help_width
    .argitect_ctx$help_width = help_width
    on.exit({ .argitect_ctx$help_width = old_help_width }, add = TRUE)

    # `default = list(name = value)`: the same as defining the variable in
    # `envir` before the call, so the usual default machinery picks it up
    if(length(default)) {
        if(!is.list(default) || is.null(names(default)) ||
           any(!nzchar(names(default)))) {
            stop_wrap("`default` should be a named list, e.g. ",
                      "list(genome = \"hg19\", output = function(values) ...).")
        }
        for(nm in names(default)) {
            if(is.function(default[[nm]])) next
            assign(nm, default[[nm]], envir = envir)
        }
    }

    # an explicit argv_str means "testing": never quit the R session
    TEST_MODE = !is.null(argv_str)

    if(TEST_MODE || is.null(get_scriptname())) {
        IS_UNDER_COMMAND_LINE = FALSE
    } else {
        IS_UNDER_COMMAND_LINE = TRUE
    }

    if(is.null(argv_str)) {
        argv_str = argitect_options("__argv_str__")
    }

    spec_info = parse_specification(list(...))

    # build argument objects
    arguments = list()
    for(i in seq_len(nrow(spec_info$spec))) {
        nm1 = spec_names(spec_info$spec[i, 1])[1]
        # a variable named "help"/"version" is the help/version switch or the
        # version string, not a logical default, so no coercion warning here
        a = if(nm1 %in% DEFAULT_ARGUMENTS) {
            suppressWarnings(SingleArgument(spec = spec_info$spec[i, 1],
                desc = spec_info$spec[i, 2], envir = envir))
        } else {
            SingleArgument(spec = spec_info$spec[i, 1],
                desc = spec_info$spec[i, 2], envir = envir)
        }
        if(nm1 %in% DEFAULT_ARGUMENTS && is_logical(a)) {
            a$has_default = TRUE
            a$default = FALSE
            a$is_mandatory = FALSE
        }
        arguments[[length(arguments) + 1]] = a
    }
    names(arguments) = vapply(arguments, function(a) a$arg_name[1], character(1))

    # attach sub-option descriptions (spec of the form "name$sub")
    if(length(spec_info$sub_opt)) {
        for(parent in names(spec_info$sub_opt)) {
            if(!parent %in% names(arguments)) {
                stop_wrap("Sub-argument description(s) are given for '", parent,
                          "', which is not an argument.")
            }
            a = arguments[[parent]]
            doc_names = names(spec_info$sub_opt[[parent]])
            declared = vapply(a$spec_value$arg_sub, function(s) s$arg_name[1], character(1))

            # fixed sub-argument set: documentation must match the declared names
            if(length(declared)) {
                extra = setdiff(doc_names, declared)
                if(length(extra)) {
                    stop_wrap("Sub-argument", if(length(extra) > 1) "s" else "",
                              " ", paste0("'", extra, "'", collapse = ", "),
                              " documented for '", parent, "' ", if(length(extra) > 1) "are" else "is",
                              " not declared in its specification.")
                }
                missing = setdiff(declared, doc_names)
                if(length(missing)) {
                    warning_wrap("Sub-argument", if(length(missing) > 1) "s" else "",
                                 " ", paste0("'", missing, "'", collapse = ", "),
                                 " of '", parent, "' ",
                                 if(length(missing) > 1) "have" else "has",
                                 " no documented description.")
                }
            }

            a$sub_opt = c(a$sub_opt, spec_info$sub_opt[[parent]])
            arguments[[parent]] = a
        }
    }

    # add the auto-generated help / version unless the user defined them
    added = character(0)
    if(!"help" %in% names(arguments)) {
        arguments$help = suppressWarnings(
            SingleArgument(spec = "help", desc = "Print help message and exit.", envir = envir))
        added = c(added, "help")
    }
    if(!"version" %in% names(arguments)) {
        arguments$version = suppressWarnings(
            SingleArgument(spec = "version", desc = "Print version information and exit.", envir = envir))
        added = c(added, "version")
    }

    # argument names and aliases must be unique (including the auto help/version)
    all_names = unlist(lapply(arguments, function(a) a$arg_name), use.names = FALSE)
    dup = unique(all_names[duplicated(all_names)])
    if(length(dup)) {
        stop_wrap("Duplicated argument name or alias: ", paste(dup, collapse = ", "), ".")
    }

    # single-letter flags
    arguments = add_short_flags(arguments)

    # append the auto-generated help / version to the last option group
    if(length(added)) {
        spec_info$opt_group[[length(spec_info$opt_group)]] =
            c(spec_info$opt_group[[length(spec_info$opt_group)]],
              which(names(arguments) %in% added))
    }

    # an argument with a computed default is optional
    if(length(default)) {
        for(nm in names(default)) {
            if(!is.function(default[[nm]])) next
            cn = canonical_name(nm, arguments)
            if(is.null(cn)) next
            arguments[[cn]]$spec_value$optional = TRUE
            arguments[[cn]]$is_mandatory = FALSE
        }
    }

    # carry the metadata of the validators (constraints, enum values, ranges,
    # file types) so that the help message and the exporters can use them
    if(length(validate)) {
        nms = names(validate)
        if(is.null(nms)) nms = rep("", length(validate))
        for(i in seq_along(validate)) {
            nm = nms[i]
            if(!nzchar(nm) || !nm %in% names(arguments)) next
            con = attr(validate[[i]], "constraint")
            if(!is.null(con)) {
                arguments[[nm]]$constraint = con
                # "cannot be used with" is symmetric, so the other side of an
                # exclusion shows the note too (a dependency is not)
                if(identical(con$type, "exclude") && length(con$other) == 1 &&
                   !is.na(con$other) && con$other %in% names(arguments)) {
                    arguments[[con$other]]$constraint =
                        list(type = "exclude", other = nm)
                }
            }
            info = attr(validate[[i]], "argitect")
            if(!is.null(info)) {
                # validate_compose() attaches a list of infos, one per part
                if(is.null(info$type)) {
                    arguments[[nm]]$validate_info =
                        c(arguments[[nm]]$validate_info, info)
                } else {
                    arguments[[nm]]$validate_info =
                        c(arguments[[nm]]$validate_info, list(info))
                }
            }
        }
    }

    # explain mode: only print the specification explanation, no parsing
    if(isTRUE(explain)) {
        print_explain_msg(arguments, file = stdout())
        return(invisible(arguments))
    }

    # parse argv
    if(is.null(argv_str)) {
        argv = commandArgs(TRUE)
    } else {
        argv = split_argv(argv_str)
    }

    # "@" directives: @import*, @export*, @template_*
    dir = parse_directives(argv)
    argv = dir$argv

    # "@show_directives" prints the help of the directives
    if(isTRUE(dir$show)) {
        print_directives()
        if(IS_UNDER_COMMAND_LINE && is.null(argitect_options("__script_name__"))) {
            q(save = "no", status = 0)
        }
        return(invisible(arguments))
    }

    # templates only need the specification, so they are generated before any
    # parsing; a run that only asks for templates stops here
    if(length(dir$templates)) {
        for(t in dir$templates) {
            write_target(template_output(arguments, t$kind), t$target)
            if(identical(t$kind, "wrapper") && .Platform$OS.type != "windows" &&
               !t$target %in% STDOUT_TARGETS) {
                Sys.chmod(t$target, "0755")
            }
        }
        if(!length(dir$exports)) {
            if(IS_UNDER_COMMAND_LINE && is.null(argitect_options("__script_name__"))) {
                q(save = "no", status = 0)
            }
            return(invisible(arguments))
        }
    }

    config = argitect_options("config")

    # "@import=file": the values from that file are used for the arguments that
    # the command line does not give, so the command line always wins; a
    # parameter file and the system environment variables are two alternative
    # sources and cannot be combined
    cfg = NULL
    if(!is.null(dir$import)) {
        err = NULL
        tryCatch({
            if(isTRUE(dir$env)) {
                stop_wrap("'@import' and '@env' cannot be used at the same time; ",
                          "they are two alternative sources for the arguments that ",
                          "the command line does not give.")
            }
            cfg_argv = config_to_argv(read_config(dir$import$type, dir$import$target), arguments)
            cfg_argv = rewrite_deprecated(cfg_argv, deprecated, arguments)$argv
            parse_argv(arguments, cfg_argv, config = config, value_sep = value_sep)
            cfg = lapply(arguments, function(a) list(value = a$value, given = a$given))
            # the command line starts from a clean state and overrides the file
            for(a in arguments) {
                a$value = NULL
                a$given = FALSE
            }
        }, error = function(e) err <<- conditionMessage(e))
        if(!is.null(err)) {
            if(IS_UNDER_COMMAND_LINE && is.null(argitect_options("__script_name__"))) {
                report_error(err, arguments, spec_info, help_head, help_foot, help_style)
            } else {
                stop_wrap(err)
            }
        }
    }

    # deprecated option names are rewritten to their replacement and warn; they
    # are not part of the specification and do not appear in the help message
    dep = rewrite_deprecated(argv, deprecated, arguments)
    argv = dep$argv

    err = NULL
    rest = character(0)
    tryCatch({
        rest = parse_argv(arguments, argv, config = config, value_sep = value_sep)
    }, error = function(e) {
        err <<- conditionMessage(e)
    })

    if(!is.null(err)) {
        if(IS_UNDER_COMMAND_LINE && is.null(argitect_options("__script_name__"))) {
            report_error(err, arguments, spec_info, help_head, help_foot, help_style)
        } else {
            stop_wrap(err)
        }
    }

    # --help
    if(isTRUE(arguments$help$value)) {
        print_help_msg(arguments, file = stdout(), head = help_head, foot = help_foot,
            template = spec_info$template,
            style = help_style, opt_group = spec_info$opt_group,
            opt_group_desc = spec_info$opt_group_desc)
        if(!is.null(argitect_options("__script_name__"))) {
            # inside source_script(): stop the sourced script quietly
            stop_script()
        } else if(IS_UNDER_COMMAND_LINE) {
            q(save = "no", status = 0)
        } else {
            return(invisible(NULL))
        }
    }

    # --version
    if(isTRUE(arguments$version$value)) {
        print_version_msg(envir, file = stdout())
        if(!is.null(argitect_options("__script_name__"))) {
            stop_script()
        } else if(IS_UNDER_COMMAND_LINE) {
            q(save = "no", status = 0)
        } else {
            return(invisible(NULL))
        }
    }

    # what the command line did not give comes from the configuration file; a
    # hash is merged key by key, so the command line can override single keys
    if(!is.null(cfg)) {
        for(nm in names(arguments)) {
            a = arguments[[nm]]
            c1 = cfg[[nm]]
            if(is.list(c1$value) &&
               identical(a$spec_value$arg_type, "%")) {
                cur = a$value
                a$value = utils::modifyList(c1$value, if(is.list(cur)) cur else list())
                if(!length(a$value)) a$value = cur
                a$given = isTRUE(a$given) || isTRUE(c1$given) || length(cur) > 0
                next
            }
            if(isTRUE(a$given)) next
            a$value = c1$value
            a$given = isTRUE(c1$given)
        }
    }

    # "@env[=prefix]": fill the arguments that were not given on the command
    # line from the system environment variables; they cannot be combined with
    # an imported configuration file
    if(isTRUE(dir$env)) {
        err = NULL
        tryCatch({
            apply_env_options(arguments, value_sep = value_sep, prefix = dir$env_prefix)
        }, error = function(e) {
            err <<- conditionMessage(e)
        })
        if(!is.null(err)) {
            if(IS_UNDER_COMMAND_LINE && is.null(argitect_options("__script_name__"))) {
                report_error(err, arguments, spec_info, help_head, help_foot, help_style)
            } else {
                stop_wrap(err)
            }
        }
    }

    # `default = list(name = function(values) ...)`: a default computed from the
    # other arguments, used when the argument is not given on the command line
    if(length(default)) {
        for(i in seq_along(default)) {
            f = default[[i]]
            if(!is.function(f)) next
            nm = names(default)[i]
            cn = canonical_name(nm, arguments)
            if(is.null(cn)) {
                stop_wrap("`default` refers to '", nm, "', which is not an argument.")
            }
            a = arguments[[cn]]
            if(!is.null(a$value)) next        # given on the command line
            vals = lapply(arguments, function(x) if(is.null(x$value)) x$default else x$value)
            names(vals) = names(arguments)
            vals = new_option_values(vals, arguments)
            v = f(vals)
            if(!is.null(v)) a$value = v
        }
    }

    # user-supplied transforms (wildcard expansion, range expansion, ...)
    err = NULL
    tryCatch({
        run_transforms(transform, arguments)
    }, error = function(e) {
        err <<- conditionMessage(e)
    })
    if(!is.null(err)) {
        if(IS_UNDER_COMMAND_LINE && is.null(argitect_options("__script_name__"))) {
            report_error(err, arguments, spec_info, help_head, help_foot, help_style)
        } else {
            stop_wrap(err)
        }
    }

    # validate mandatory / ranges
    err = NULL
    tryCatch({
        validate_all(arguments)
    }, error = function(e) {
        err <<- conditionMessage(e)
    })

    if(!is.null(err)) {
        if(IS_UNDER_COMMAND_LINE && is.null(argitect_options("__script_name__"))) {
            report_error(err, arguments, spec_info, help_head, help_foot, help_style)
        } else {
            stop_wrap(err)
        }
    }

    # user-supplied validators (allowed values, paths, mutual exclusion, ...)
    err = NULL
    tryCatch({
        run_validators(validate, arguments)
    }, error = function(e) {
        err <<- conditionMessage(e)
    })

    if(!is.null(err)) {
        if(IS_UNDER_COMMAND_LINE && is.null(argitect_options("__script_name__"))) {
            report_error(err, arguments, spec_info, help_head, help_foot, help_style)
        } else {
            stop_wrap(err)
        }
    }

    # parameter export requested with @export=...: write the effective values
    # (defaults included, sub-arguments filled in) and stop here; the script
    # body is not run
    if(length(dir$exports)) {
        for(e in dir$exports) write_export(arguments, e$type, e$target)
        if(IS_UNDER_COMMAND_LINE && is.null(argitect_options("__script_name__"))) {
            q(save = "no", status = 0)
        }
        return(invisible(arguments))
    }

    export_to_env(arguments, envir = envir)

    # the tokens after the terminating token ("--" by default) are handed to the
    # script as a variable, so that they can be passed on to another program
    assign(".argitect_rest", rest, envir = envir)

    invisible(arguments)
}



# ============================================================
# Specification parsing
# ============================================================

# extract all argument names (first name and aliases) from a raw spec string
spec_names = function(spec) {
    name_part = strsplit(spec, "=", fixed = TRUE)[[1]][1]
    name_part = sub("!$", "", name_part)
    strsplit(name_part, "|", fixed = TRUE)[[1]]
}

parse_specification = function(spec_list) {
    if(length(spec_list) == 1) {
        spec = spec_list[[1]]
    } else {
        spec = unlist(spec_list, use.names = FALSE)
    }

    template = NULL
    if(is.matrix(spec)) {
        if(ncol(spec) != 2) {
            stop_wrap("If the specification is a matrix, it should be a two-column matrix.")
        }
    } else if(is.vector(spec)) {
        if(length(spec) == 1) {
            template = spec
            template = sub("^\\n", "", template)
            # "<.opt arg=i>" is an explicit spelling of "<arg=i>"
            template = normalize_template_codes(template, ".opt")
            # evaluate "{{ ... }}" chunks before the template is parsed
            template = render_desc(template, .envir = glue_env())
            spec = parse_spec_template(template)
            if(nrow(spec) == 0) stop_wrap("Cannot detect argument specification in the template.")
        } else if(length(spec) %% 2) {
            stop_wrap("Since the specification is a vector, it should have an even number of elements.")
        } else {
            spec = matrix(spec, ncol = 2, byrow = TRUE)
        }
    } else {
        stop_wrap("Wrong specification.")
    }

    # extract sub-option descriptions: "name$sub"
    l_sub = grepl("\\w+\\$\\S+$", spec[, 1])
    sub_opt = NULL
    if(sum(l_sub)) {
        sub_opt = lapply(split(seq_len(nrow(spec))[l_sub],
                gsub("\\$.*$", "", spec[l_sub, 1])), function(ind) {
            nm = gsub("^.*?\\$", "", spec[ind, 1])
            structure(spec[ind, 2], names = nm)
        })
    }
    spec = spec[!l_sub, , drop = FALSE]

    # detect option groups (separator lines)
    l_group = grepl("^[-=+#%]*$", spec[, 1])
    if(any(l_group)) {
        opt_group = list()
        opt_group_desc = NULL
        i_group = 0
        i_opt = 0
        if(!l_group[1]) {
            opt_group[[1]] = list()
            opt_group_desc = ""
            i_group = 1
        }
        for(i in seq_along(l_group)) {
            if(l_group[i]) {
                i_group = i_group + 1
                opt_group[[i_group]] = list()
                opt_group_desc = c(opt_group_desc, spec[i, 2])
            } else {
                i_opt = i_opt + 1
                opt_group[[i_group]] = c(opt_group[[i_group]], i_opt)
            }
        }
        spec = spec[!l_group, , drop = FALSE]
    } else {
        opt_group = list(seq_len(nrow(spec)))
        opt_group_desc = "Options:"
    }

    list(spec = spec, template = template, opt_group = opt_group,
         opt_group_desc = opt_group_desc, sub_opt = sub_opt)
}


parse_spec_template = function(template, tag = argitect_options("template_tag")) {
    lt = find_code(tag, template)
    code = lt$code
    spec = cbind(code, rep("", length(code)))
    spec = spec[!grepl("^#", spec[, 1]), , drop = FALSE]
    spec
}


# ============================================================
# Short-flag detection
# ============================================================

add_short_flags = function(arguments) {
    # explicit single-letter aliases are already taken
    taken = unique(unlist(lapply(arguments, function(a) {
        a$arg_name[nchar(a$arg_name) == 1]
    }), use.names = FALSE))

    # count the first letter of every multi-char name (first name and aliases)
    first_letters = unlist(lapply(arguments, function(a) {
        vapply(a$arg_name, function(nm) {
            if(nchar(nm) > 1) substr(nm, 1, 1) else NA_character_
        }, character(1))
    }), use.names = FALSE)
    first_letters = first_letters[!is.na(first_letters)]
    tb = table(first_letters)

    for(i in seq_along(arguments)) {
        a = arguments[[i]]
        # add the first letter of each multi-char name as a short flag if it is
        # unique and not already used as an explicit alias elsewhere
        for(nm in a$arg_name) {
            if(nchar(nm) == 1) next  # single-char alias is already an explicit flag
            le = substr(nm, 1, 1)
            if(tb[[le]] == 1 && !le %in% taken && !le %in% a$arg_name) {
                a$arg_name = c(a$arg_name, le)
                if(!nzchar(a$flag)) a$flag = le
            }
        }
        arguments[[i]] = a
    }
    arguments
}


# ============================================================
# Native command-line parser
# ============================================================

norm_key = function(x, ignore_case = FALSE) {
    x = gsub("[-_]", "", x)
    if(ignore_case) x = tolower(x)
    x
}


build_lookup = function(arguments, ignore_case = FALSE) {
    long = list()
    flag = list()

    for(i in seq_along(arguments)) {
        a = arguments[[i]]
        for(nm in a$arg_name) {
            if(nchar(nm) == 1) {
                if(is.null(flag[[nm]])) flag[[nm]] = i
            }
            k = norm_key(nm, ignore_case)
            if(is.null(long[[k]])) long[[k]] = i
        }
        if(nzchar(a$flag)) {
            if(is.null(flag[[a$flag]])) flag[[a$flag]] = i
        }
    }

    list(long = long, flag = flag, all_keys = names(long))
}


is_value_taking = function(a) {
    sv = a$spec_value
    if(isTRUE(sv$counting)) return(FALSE)
    !(sv$arg_type == "$" && sv$arg_mode == "l")
}


is_logical = function(a) {
    sv = a$spec_value
    sv$arg_type == "$" && sv$arg_mode == "l"
}


# try every negation form for a logical option:
#   --no-X, --not-X, --noX, --notX, --X!, --!X
try_negation = function(name, arguments, lookup, ignore_case) {
    bases = character(0)
    if(startsWith(name, "no-")) bases = c(bases, substr(name, 4, nchar(name)))
    if(startsWith(name, "not-")) bases = c(bases, substr(name, 5, nchar(name)))
    if(startsWith(name, "no")) bases = c(bases, substr(name, 3, nchar(name)))
    if(startsWith(name, "not")) bases = c(bases, substr(name, 4, nchar(name)))
    if(startsWith(name, "!")) bases = c(bases, substr(name, 2, nchar(name)))
    if(nchar(name) > 1 && substr(name, nchar(name), nchar(name)) == "!") {
        bases = c(bases, substr(name, 1, nchar(name) - 1))
    }
    for(base in unique(bases)) {
        if(!nchar(base)) next
        bkey = norm_key(base, ignore_case)
        idx = lookup$long[[bkey]]
        if(!is.null(idx) && (is_logical(arguments[[idx]]) ||
                             isTRUE(arguments[[idx]]$spec_value$counting))) {
            return(list(index = idx, negate = TRUE))
        }
    }
    NULL
}


# does a token look like an option rather than a value? "values" says that
# values are being collected for an option, and "numeric_value" that a numeric
# positional argument is declared; in both cases "-Inf" (in any case) is a
# value, while at the position of a new option it is an option name or a bundle
# of one-letter names (e.g. -I -n -f)
looks_like_option = function(tok, values = FALSE, numeric_value = FALSE) {
    if(identical(tok, "-")) return(FALSE)  # "-" means standard input (a value)
    if(grepl("^-", tok)) {
        # a negative number is a value, not an option: -1, -1.5, -1e-3, -.5
        if(grepl("^-[0-9]", tok)) return(FALSE)
        if(grepl("^-\\.[0-9]", tok)) return(FALSE)
        if((values || numeric_value) && grepl("^-inf$", tok, ignore.case = TRUE)) {
            return(FALSE)
        }
        return(TRUE)
    }
    FALSE
}


# suggest the closest known option name for an unrecognized one
suggest_option = function(name, lookup) {
    keys = lookup$all_keys
    if(length(keys) == 0) return("")
    key = norm_key(name)
    if(!nzchar(key)) return("")
    d = utils::adist(key, keys)[1, ]
    k = which.min(d)
    if(!length(k)) return("")
    if(d[k] <= max(1, nchar(key) %/% 3)) {
        paste0(" Did you mean '--", keys[k], "'?")
    } else {
        ""
    }
}

# resolve a long option name (exact -> negation -> unique prefix)
resolve_long = function(name, arguments, lookup, ignore_case) {
    key = norm_key(name, ignore_case)

    idx = lookup$long[[key]]
    if(!is.null(idx)) return(list(index = idx, negate = FALSE))

    # negation --no-X / --not-X / --X! / --!X
    neg = try_negation(name, arguments, lookup, ignore_case)
    if(!is.null(neg)) return(neg)

    # unique prefix (auto abbreviation)
    cand = lookup$all_keys[startsWith(lookup$all_keys, key)]
    if(length(cand) == 1) {
        return(list(index = lookup$long[[cand]], negate = FALSE))
    } else if(length(cand) > 1) {
        stop_wrap("Option '--", name, "' is ambiguous.")
    }

    stop_wrap("Unknown option: '--", name, "'.", suggest_option(name, lookup))
}


# resolve a short (single-dash) body; returns index + negate + attached value
resolve_short = function(body, arguments, lookup, bundling, ignore_case) {
    # single character
    if(nchar(body) == 1) {
        idx = lookup$flag[[body]]
        if(!is.null(idx)) return(list(index = idx, negate = FALSE, attached = NULL))
        key = norm_key(body, ignore_case)
        cand = lookup$all_keys[startsWith(lookup$all_keys, key)]
        if(length(cand) == 1) return(list(index = lookup$long[[cand]], negate = FALSE, attached = NULL))
        if(length(cand) > 1) stop_wrap("Option '-", body, "' is ambiguous.")
        stop_wrap("Unknown option: '-", body, "'.", suggest_option(body, lookup))
    }

    # multi character: long name / abbreviation first
    key = norm_key(body, ignore_case)
    idx = lookup$long[[key]]
    if(!is.null(idx)) return(list(index = idx, negate = FALSE, attached = NULL))
    cand = lookup$all_keys[startsWith(lookup$all_keys, key)]
    if(length(cand) == 1) return(list(index = lookup$long[[cand]], negate = FALSE, attached = NULL))

    # negation (e.g. -no-verbose, -verbose!)
    neg = try_negation(body, arguments, lookup, ignore_case)
    if(!is.null(neg)) return(list(index = neg$index, negate = TRUE, attached = NULL))

    # bundling / attached value
    if(bundling) {
        ch = substr(body, 1, 1)
        idx2 = lookup$flag[[ch]]
        if(!is.null(idx2)) {
            rest = substr(body, 2, nchar(body))
            if(isTRUE(arguments[[idx2]]$spec_value$counting) && nzchar(rest) &&
               grepl("^[0-9]+$", rest)) {
                return(list(index = idx2, negate = FALSE, attached = rest))
            }
            if(is_value_taking(arguments[[idx2]])) {
                return(list(index = idx2, negate = FALSE, attached = rest))
            } else {
                # logical flag; the caller will process the rest as a bundle
                return(list(index = idx2, negate = FALSE, attached = NULL, rest = rest))
            }
        }
    }

    stop_wrap("Unknown option: '-", body, "'.", suggest_option(body, lookup))
}


# gather subsequent value tokens for an array/hash option
gather_values = function(arguments, idx, first_values, argv, i, ignore_case, force_min = 0) {
    a = arguments[[idx]]
    sv = a$spec_value
    maxv = MAX_NV
    if(sv$arg_type %in% c("@", "#") && is.numeric(sv$arg_range) && length(sv$arg_range) == 2) {
        maxv = sv$arg_range[2]
    }

    vals = first_values
    while(length(vals) < maxv && i + 1 <= length(argv)) {
        nxt = argv[[i + 1]]
        if(looks_like_option(nxt, values = TRUE) && length(vals) >= force_min) break
        vals = c(vals, nxt)
        i = i + 1
    }
    list(values = vals, i = i)
}


# consume values for a matched option starting at position i
consume = function(arguments, idx, negate, inline, has_inline, argv, i, ignore_case, value_sep = ",") {
    a = arguments[[idx]]
    sv = a$spec_value
    type = sv$arg_type
    mode = sv$arg_mode

    a$given = TRUE

    # counting option: "--verbose" adds one, "--verbose 2" or "-v2" sets 2, and
    # "--no-verbose" or "-v0" sets 0
    if(isTRUE(sv$counting)) {
        val = NULL
        if(has_inline && nzchar(inline)) {
            val = inline
        } else if(!negate && i + 1 <= length(argv) && grepl("^[0-9]+$", argv[i + 1])) {
            i = i + 1
            val = argv[i]
        }
        if(negate) {
            a$value = 0L
        } else if(!is.null(val)) {
            if(is.na(suppressWarnings(as.integer(val)))) {
                stop_wrap("Option '--", a$arg_name[1], "' should be followed by an integer.")
            }
            a$value = as.integer(val)
        } else {
            a$value = (if(is.null(a$value)) 0L else a$value) + 1L
        }
        return(i)
    }

    # logical
    if(type == "$" && mode == "l") {
        a$value = !negate
        return(i)
    }

    first = character(0)
    if(has_inline) first = inline

    if(type == "$") {
        if(length(first)) {
            val = first
        } else {
            if(i + 1 > length(argv)) stop_wrap("Option '--", a$arg_name[1], "' requires an argument.")
            i = i + 1
            val = argv[[i]]
        }
        a$value = convert_value(val, mode, name = a$arg_name[1])
        return(i)

    } else if(type == "@") {
        if(is.character(sv$arg_range)) {
            # fixed-key array -> named vector built from key=value pairs
            g = gather_values(arguments, idx, first, argv, i, ignore_case)
            assign_named_vector(a, g$values, value_sep = value_sep)
            return(g$i)
        }
        g = gather_values(arguments, idx, first, argv, i, ignore_case)
        if(length(g$values)) {
            cv = convert_value(g$values, mode, name = a$arg_name[1], expand_range = TRUE)
            a$value = c(a$value, cv)
        }
        return(g$i)

    } else if(type == "#") {
        # a positional option may also be given as an option; with a fixed key
        # set it behaves exactly like "@{...}"
        g = gather_values(arguments, idx, first, argv, i, ignore_case)
        if(is.character(sv$arg_range)) {
            assign_named_vector(a, g$values, value_sep = value_sep, positional = TRUE)
            return(g$i)
        }
        if(length(g$values)) {
            cv = convert_value(g$values, mode, name = a$arg_name[1], expand_range = TRUE)
            a$value = c(a$value, cv)
        }
        return(g$i)

    } else if(type == "%") {
        g = gather_values(arguments, idx, first, argv, i, ignore_case)
        assign_hash(a, g$values, value_sep = value_sep)
        return(g$i)
    }

    stop_wrap("Unknown argument type: ", type)
}


# find a sub-argument by name or alias
find_sub = function(subs, nm, partial = FALSE, hash = NULL) {
    for(s in subs) {
        if(nm %in% s$arg_name) return(s)
    }
    if(partial && nzchar(nm)) {
        keys = unique(unlist(lapply(subs, function(s) s$arg_name)))
        hit = keys[startsWith(keys, nm)]
        if(length(hit) > 1) {
            stop_wrap("Sub-argument '", nm, "' of option '", hash,
                      "' is ambiguous; it could be '", paste(hit, collapse = "', '"), "'.")
        }
        if(length(hit) == 1) {
            for(s in subs) {
                if(hit %in% s$arg_name) return(s)
            }
        }
    }
    NULL
}

# a "did you mean" hint for an unknown sub-argument name
suggest_sub = function(nm, subs) {
    keys = unique(unlist(lapply(subs, function(s) s$arg_name)))
    if(length(keys) == 0 || !nzchar(nm)) return("")
    d = utils::adist(nm, keys)[1, ]
    k = which.min(d)
    if(length(k) && d[k] <= max(1, nchar(nm) %/% 3)) {
        paste0(" Did you mean '", keys[k], "'?")
    } else {
        ""
    }
}


# whether a raw value can be converted to a mode without error
matches_type = function(x, mode) {
    # a numeric range such as "1-3" or "-1 - 3" counts as a numeric value when
    # a separator is being detected
    if(mode %in% c("i", "f") && length(x) == 1 && grepl(NUM_RANGE_RX, x)) return(TRUE)
    res = tryCatch(convert_value(x, mode), error = function(e) e)
    !inherits(res, "error")
}


# auto-detect the separator of a vector value among c(",", ";", ":", "|", "/")
# returns the first separator whose split satisfies the type and count, or NULL
detect_value_sep = function(val, mode, rng, allow_space = FALSE) {
    # a value that is a range in itself ("1:3", "1-3", "1..3") must not be split
    # on the ":" separator, so that it is expanded as a whole
    if(mode %in% c("i", "f") && grepl(NUM_RANGE_RX, val)) return(NULL)

    seps = c(",", ";", ":", "|", "/")
    # whitespace is only a candidate where it cannot be part of a value: for the
    # values of a sub-argument (see split_value()) and for numbers, which never
    # contain a space
    if(allow_space || mode %in% c("i", "f")) seps = c(seps, " ")
    for(sep in seps) {
        parts = split_value(val, sep)
        if(length(parts) < 2) next
        if(!all(vapply(parts, function(p) matches_type(p, mode), logical(1)))) next
        if(is.numeric(rng) && length(rng) == 2) {
            if(length(parts) < rng[1] || length(parts) > rng[2]) next
        }
        return(sep)
    }
    NULL
}


# split a value by a separator; " " means any whitespace
split_value = function(val, sep) {
    if(identical(sep, " ")) {
        parts = strsplit(val, "\\s+")[[1]]
        parts = trimws(parts)
        return(parts[nzchar(parts)])
    }
    strsplit(val, sep, fixed = TRUE)[[1]]
}

# assign key=value pairs to a fixed-key array (stored as a named vector)
assign_named_vector = function(a, vals, value_sep = ",", positional = FALSE) {
    sv = a$spec_value
    keys = sv$arg_range
    alias = attr(keys, "alias")

    # start from the default value when available, so the command line only
    # overrides the keys that are actually provided
    cur = if(is.null(a$value)) {
        if(a$has_default && !is.null(a$default)) a$default else {
            switch(sv$arg_mode, i = integer(0), f = numeric(0), o = integer(0),
                   s = character(0), l = logical(0))
        }
    } else a$value

    bare = character(0)
    for(v in vals) {
        if(!grepl("=", v, fixed = TRUE)) {
            # only a positional argument takes bare values, in declaration order
            if(!positional) {
                stop_wrap("Option '", a$arg_name[1], "' expects key=value pairs.")
            }
            bare = c(bare, v)
            next
        }
        pos = regexpr("=", v, fixed = TRUE)[1]
        nm = substr(v, 1, pos - 1)
        val = substr(v, pos + 1, nchar(v))
        if(!is.null(alias) && nm %in% names(alias)) nm = alias[[nm]]
        if(!nm %in% keys && !isTRUE(attr(keys, "open"))) {
            stop_wrap("Unknown key '", nm, "' for option '", a$arg_name[1], "'.")
        }
        cur[nm] = convert_value(val, sv$arg_mode, name = paste0(a$arg_name[1], " ", nm))
    }

    # bare values are assigned to the keys in declaration order, so that
    # "--foo 1 2" and "--foo a=1 b=2" mean the same for "foo=i#{a,b}"
    if(length(bare)) {
        left = keys[!keys %in% names(cur)]
        cv = convert_value(bare, sv$arg_mode, name = a$arg_name[1], expand_range = TRUE)
        if(length(cv) > length(left)) {
            stop_wrap("Too many values for '", a$arg_name[1], "': expected at most ",
                      length(keys), ", got ", length(cv), ".")
        }
        for(i in seq_along(cv)) cur[left[i]] = cv[i]
    }
    a$value = cur
}


# assign name=value pairs (and bare positional values) to a hash argument
assign_hash = function(a, vals, value_sep = ",") {
    sv = a$spec_value
    subs = sv$arg_sub
    cur = if(is.null(a$value)) list() else a$value

    bare = character(0)

    # a closed key set allows a unique prefix of a sub-argument name, like an
    # option name; a set closed by a trailing comma accepts any key
    closed = length(subs) > 0 && !isTRUE(attr(sv$arg_range, "open"))

    for(v in vals) {
        if(grepl("=", v, fixed = TRUE)) {
            pos = regexpr("=", v, fixed = TRUE)[1]
            nm = substr(v, 1, pos - 1)
            val = substr(v, pos + 1, nchar(v))

            sub = find_sub(subs, nm, partial = closed, hash = a$arg_name[1])
            if(is.null(sub)) {
                if(!closed) {
                    cur[[nm]] = convert_value(val, sv$arg_mode, name = paste0(a$arg_name[1], " ", nm))
                } else {
                    stop_wrap("Unknown key '", nm, "' for hash option '", a$arg_name[1], "'.",
                              suggest_sub(nm, subs))
                }
            } else if(isTRUE(sub$counting)) {
                # a counting sub-argument: "key=3" sets 3, "key" adds one and
                # "no-key" resets it to 0
                n = suppressWarnings(as.integer(val))
                if(is.na(n)) {
                    stop_wrap("Sub-argument '", sub$arg_name[1], "' of option '",
                              a$arg_name[1], "' should be an integer.")
                }
                cur[[sub$arg_name[1]]] = n
            } else {
                m = if(is.na(sub$arg_mode)) sv$arg_mode else sub$arg_mode
                if(sub$arg_type %in% c("@", "#")) {
                    # a vector sub-argument: split the value by the separator;
                    # "#" is treated like "@" here, since the key is already
                    # given by the hash and cannot be positional
                    sep = value_sep
                    if(identical(sep, "auto")) {
                        sep = detect_value_sep(val, m, sub$arg_range, allow_space = TRUE)
                    }
                    vals2 = if(is.null(sep)) val else split_value(val, sep)
                    cv = convert_value(vals2, m, name = paste0(a$arg_name[1], " ", sub$arg_name[1]),
                                       expand_range = TRUE)
                    cur[[sub$arg_name[1]]] = c(cur[[sub$arg_name[1]]], cv)
                } else {
                    cv = convert_value(val, m, name = paste0(a$arg_name[1], " ", sub$arg_name[1]))
                    cur[[sub$arg_name[1]]] = cv
                }
            }
        } else {
            # bare token: a logical sub-argument name, its negation, a bundle
            # of one-letter names ("vvv"), or a positional value; a prefix is
            # only accepted for a logical or counting sub-argument, since a
            # bare token may also be a positional value
            sub = find_sub(subs, v, hash = a$arg_name[1])
            if(is.null(sub) && closed) {
                p = find_sub(subs, v, partial = TRUE, hash = a$arg_name[1])
                if(!is.null(p) && (isTRUE(p$counting) ||
                   (p$arg_type == "$" && p$arg_mode == "l"))) {
                    sub = p
                }
            }
            if(!is.null(sub)) {
                if(isTRUE(sub$counting)) {
                    cur[[sub$arg_name[1]]] =
                        (if(is.null(cur[[sub$arg_name[1]]])) 0L else cur[[sub$arg_name[1]]]) + 1L
                } else if(sub$arg_type == "$" && sub$arg_mode == "l") {
                    cur[[sub$arg_name[1]]] = TRUE
                } else {
                    # a sub-argument that takes a value cannot be given by its
                    # bare name: the token is a positional value, e.g.
                    # "--arg 1 2 3 a" for "arg=%{a=i#{}, b=s#}"
                    bare = c(bare, v)
                }
            } else {
                # negation of a logical sub-argument: no-bar / not-bar
                neg_base = NULL
                for(prefix in c("no-", "not-")) {
                    if(startsWith(v, prefix)) {
                        base = substr(v, nchar(prefix) + 1, nchar(v))
                        sub2 = find_sub(subs, base)
                        if(is.null(sub2) && closed) {
                            p = find_sub(subs, base, partial = TRUE, hash = a$arg_name[1])
                            if(!is.null(p) && (isTRUE(p$counting) ||
                               (p$arg_type == "$" && p$arg_mode == "l"))) {
                                sub2 = p
                                base = p$arg_name[1]
                            }
                        }
                        if(!is.null(sub2) && (isTRUE(sub2$counting) ||
                            (sub2$arg_type == "$" && sub2$arg_mode == "l"))) {
                            neg_base = base
                            break
                        }
                    }
                }
                if(!is.null(neg_base)) {
                    sub2 = find_sub(subs, neg_base)
                    cur[[sub2$arg_name[1]]] = if(isTRUE(sub2$counting)) 0L else FALSE
                } else {
                    # a bundle of one-letter names, e.g. "vvv" for a counting
                    # sub-argument or "av" for a logical one followed by it
                    chars = strsplit(v, "")[[1]]
                    subs2 = if(closed && length(chars) > 1) {
                        lapply(chars, function(ch) find_sub(subs, ch, hash = a$arg_name[1]))
                    } else {
                        list()
                    }
                    if(length(subs2) && !any(vapply(subs2, is.null, logical(1))) &&
                       all(vapply(subs2, function(s) isTRUE(s$counting) ||
                           (s$arg_type == "$" && s$arg_mode == "l"), logical(1)))) {
                        for(s2 in subs2) {
                            if(isTRUE(s2$counting)) {
                                cur[[s2$arg_name[1]]] =
                                    (if(is.null(cur[[s2$arg_name[1]]])) 0L else cur[[s2$arg_name[1]]]) + 1L
                            } else {
                                cur[[s2$arg_name[1]]] = TRUE
                            }
                        }
                    } else {
                        bare = c(bare, v)
                    }
                }
            }
        }
    }

    # fill positional (#) sub-arguments with bare values, in declaration order
    if(length(bare)) {
        pos_idx = which(vapply(subs, function(s) identical(s$arg_type, "#"), logical(1)))
        if(length(pos_idx) == 0) {
            stop_wrap("Option '", a$arg_name[1], "' expects name=value pairs.",
                      suggest_sub(bare[1], subs))
        }
        # a multi-value positional sub-argument may be given either as
        # separate tokens ("a b c") or as one comma-separated token ("a,b,c")
        split_bare = function(x, m, rng) {
            sep = value_sep
            if(identical(sep, "auto")) sep = detect_value_sep(x, m, rng)
            if(is.null(sep)) return(x)
            strsplit(x, sep, fixed = TRUE)[[1]]
        }

        k = 1L
        n_pos = length(pos_idx)
        for(j in seq_along(pos_idx)) {
            sub = subs[[pos_idx[j]]]
            m = if(is.na(sub$arg_mode)) sv$arg_mode else sub$arg_mode
            rng = sub$arg_range
            single = is.numeric(rng) && rng[1] == 1 && rng[2] == 1
            last = (j == n_pos)
            if(k > length(bare)) break
            if(single) {
                cur[[sub$arg_name[1]]] = convert_value(bare[k], m, name = paste0(a$arg_name[1], " ", sub$arg_name[1]))
                k = k + 1L
            } else if(last) {
                taken = character(0)
                while(k <= length(bare)) {
                    taken = c(taken, split_bare(bare[k], m, rng))
                    k = k + 1L
                }
                cur[[sub$arg_name[1]]] = convert_value(taken, m, name = paste0(a$arg_name[1], " ", sub$arg_name[1]))
            } else {
                # variable positional, not last: greedily take values matching the type
                mx = if(is.numeric(rng)) rng[2] else MAX_NV
                taken = character(0)
                while(k <= length(bare) && length(taken) < mx) {
                    cand = split_bare(bare[k], m, rng)
                    if(!all(vapply(cand, function(z) matches_type(z, m), logical(1)))) break
                    taken = c(taken, cand)
                    k = k + 1L
                }
                cur[[sub$arg_name[1]]] = convert_value(taken, m, name = paste0(a$arg_name[1], " ", sub$arg_name[1]))
            }
        }
        if(k <= length(bare)) {
            stop_wrap("Too many positional values for hash option '", a$arg_name[1], "'.")
        }
    }

    a$value = cur
}


# main argv parser
# read a JSON/YAML config file (or stdin for "-"/"stdin") and turn it into
# a vector of command-line tokens
# convert a parsed config list into command-line tokens
# "name=value" strings, e.g. from ["x=1", "y=2"] in the config file (JSON keeps
# them as a list, YAML as a character vector)
is_kv_list = function(v) {
    ok = function(x) {
        is.character(x) && length(x) == 1 && grepl("=", x, fixed = TRUE)
    }
    if(is.character(v)) return(length(v) > 0 && all(grepl("=", v, fixed = TRUE)))
    if(is.list(v) && is.null(names(v))) {
        return(length(v) > 0 && all(vapply(v, ok, logical(1))))
    }
    FALSE
}

config_to_argv = function(cfg_list, arguments) {
    argv = character(0)
    for(nm in names(cfg_list)) {
        v = cfg_list[[nm]]
        if(is.null(v)) next
        key = paste0("--", gsub("_", "-", nm))
        a = arguments[[nm]]
        if(is.null(a)) stop_wrap("Unknown key '", nm, "' in the config file.")
        sv = a$spec_value

        if(sv$arg_type == "$" && sv$arg_mode == "l") {
            if(isTRUE(v)) {
                argv = c(argv, key)
            } else if(isFALSE(v) && isTRUE(sv$negatable)) {
                argv = c(argv, paste0("--no-", gsub("_", "-", nm)))
            }
            next
        }

        # a hash, or a vector with a fixed key set, is written as an object of
        # name=value pairs
        if(sv$arg_type == "%" || (sv$arg_type == "@" && is.character(sv$arg_range))) {
            if(is.list(v) && !is.null(names(v))) {
                for(k in names(v)) {
                    argv = c(argv, key, paste0(k, "=", paste(as.character(v[[k]]), collapse = ",")))
                }
            } else if(is_kv_list(v)) {
                # already "name=value" strings
                argv = c(argv, key, unlist(v, use.names = FALSE))
            } else {
                stop_wrap("Key '", nm, "' in the config file should be an object ",
                          "(name=value pairs).")
            }
            next
        }

        argv = c(argv, key, as.character(unlist(v)))
    }
    argv
}


# parse command-line tokens; with `stop_at_positional = TRUE` the parsing stops
# at the first token that is not an option and the remaining tokens are returned
# (used by sub_commands() to split the parent options from the sub-command)
parse_argv = function(arguments, argv, config = NULL, value_sep = ",",
                      stop_at_positional = FALSE) {
    if(is.null(config)) config = character(0)

    bundling = !("no_bundling" %in% config)
    ignore_case = ("ignore_case" %in% config) && !("no_ignore_case" %in% config)

    # the token that terminates the parsing; "" disables it
    end_marker = argitect_options("end_of_options")
    if(is.null(end_marker) || is.na(end_marker)) end_marker = ""

    lookup = build_lookup(arguments, ignore_case)

    # with a numeric positional argument, "-Inf" is one of its values rather
    # than an option (see looks_like_option())
    has_numeric_positional = any(vapply(arguments, function(a) {
        identical(a$spec_value$arg_type, "#") &&
            a$spec_value$arg_mode %in% c("i", "f")
    }, logical(1)))

    n = length(argv)
    i = 1L
    positional = character(0)
    rest = character(0)

    while(i <= n) {
        tok = argv[[i]]

        # everything after the terminating token (argitect_options("end_of_options"),
        # "--" by default) is left to the script: it is neither parsed as an
        # option nor assigned to a positional argument, and it is exported to
        # `envir` as ".argitect_rest" (see argitect())
        if(end_marker != "" && identical(tok, end_marker)) {
            rest = if(i < n) argv[(i + 1):n] else character(0)
            break
        }

        # a single "-" is a normal value (commonly used to mean standard
        # input); it is never parsed as an option name
        if(identical(tok, "-")) {
            positional = c(positional, tok)
            i = i + 1
            next
        }

        if(grepl("^--", tok)) {
            body = substr(tok, 3, nchar(tok))
            if(nchar(body) == 0) {
                if(nzchar(end_marker)) {
                    stop_wrap("Unknown option: '--'. The terminating token is '",
                              end_marker, "' (see argitect_options(\"end_of_options\")).")
                }
                stop_wrap("Unknown option: '--'. The terminator is disabled",
                          " (see argitect_options(\"end_of_options\")).")
            }
            eq = regexpr("=", body, fixed = TRUE)[1]
            if(eq > 0) {
                name = substr(body, 1, eq - 1)
                inline = substr(body, eq + 1, nchar(body))
                has_inline = TRUE
            } else {
                name = body
                inline = ""
                has_inline = FALSE
            }
            m = resolve_long(name, arguments, lookup, ignore_case)
            i = consume(arguments, m$index, m$negate, inline, has_inline, argv, i, ignore_case, value_sep = value_sep)

        } else if(grepl("^-", tok) && nchar(tok) > 1 &&
                  looks_like_option(tok, numeric_value = has_numeric_positional)) {
            body = substr(tok, 2, nchar(tok))
            eq = regexpr("=", body, fixed = TRUE)[1]
            if(eq > 0) {
                name = substr(body, 1, eq - 1)
                inline = substr(body, eq + 1, nchar(body))
                has_inline = TRUE
            } else {
                name = body
                inline = ""
                has_inline = FALSE
            }

            m = resolve_short(name, arguments, lookup, bundling, ignore_case)

            if(!is.null(m$rest)) {
                # a flag followed by a bundle of more flags, e.g. -ab where a is logical
                a1 = arguments[[m$index]]
                a1$given = TRUE
                if(isTRUE(a1$spec_value$counting)) {
                    a1$value = (if(is.null(a1$value)) 0L else a1$value) + 1L
                } else {
                    a1$value = !m$negate
                }
                rest = m$rest
                j = 1L
                while(j <= nchar(rest)) {
                    ch = substr(rest, j, j)
                    idx2 = lookup$flag[[ch]]
                    if(is.null(idx2)) stop_wrap("Unknown option: '-", ch, "'.")
                    a2 = arguments[[idx2]]
                    a2$given = TRUE
                    if(isTRUE(a2$spec_value$counting)) {
                        attached = if(j < nchar(rest)) substr(rest, j + 1, nchar(rest)) else ""
                        if(nzchar(attached) && grepl("^[0-9]+$", attached)) {
                            i = consume(arguments, idx2, FALSE, attached, TRUE, argv, i, ignore_case, value_sep = value_sep)
                            j = nchar(rest) + 1L
                        } else {
                            a2$value = (if(is.null(a2$value)) 0L else a2$value) + 1L
                            j = j + 1L
                        }
                    } else if(is_value_taking(a2)) {
                        attached = if(j < nchar(rest)) substr(rest, j + 1, nchar(rest)) else ""
                        if(nzchar(attached)) {
                            i = consume(arguments, idx2, FALSE, attached, TRUE, argv, i, ignore_case, value_sep = value_sep)
                        } else {
                            i = consume(arguments, idx2, FALSE, "", FALSE, argv, i, ignore_case, value_sep = value_sep)
                        }
                        j = nchar(rest) + 1L
                    } else {
                        a2$value = TRUE
                        j = j + 1L
                    }
                }
            } else {
                if(!is.null(m$attached) && nzchar(m$attached)) {
                    i = consume(arguments, m$index, m$negate, m$attached, TRUE, argv, i, ignore_case, value_sep = value_sep)
                } else {
                    i = consume(arguments, m$index, m$negate, inline, has_inline, argv, i, ignore_case, value_sep = value_sep)
                }
            }

        } else {
            if(stop_at_positional) {
                rest = argv[i:length(argv)]
                break
            }
            positional = c(positional, tok)
        }

        i = i + 1
    }

    assign_positional(arguments, positional, value_sep = value_sep)

    invisible(rest)
}


# assign leftover positional tokens to "#" arguments in declaration order
assign_positional = function(arguments, positional, value_sep = ",") {
    # --help / --version should work even when required positionals are absent
    if(isTRUE(arguments$help$value) || isTRUE(arguments$version$value)) return(invisible(NULL))

    idxs = which(vapply(arguments, function(a) identical(a$spec_value$arg_type, "#"), logical(1)))
    np = length(positional)

    # no positional token on the command line: a value may still be supplied by
    # the environment or by a default, and the mandatory check happens later
    if(np == 0) return(invisible(NULL))

    if(length(idxs) == 0) {
        if(np) {
            stop_wrap("Unexpected positional argument(s): ", paste(positional, collapse = " "),
                      ". No positional argument is declared in the specification.")
        }
        return(invisible(NULL))
    }

    n = length(idxs)

    # the minimum number of tokens each positional argument needs
    mins = vapply(idxs, function(i) {
        rng = arguments[[i]]$spec_value$arg_range
        if(is.character(rng)) return(length(rng))
        rng[1]
    }, numeric(1))

    k = 1L
    for(j in seq_len(n)) {
        a = arguments[[idxs[j]]]
        rng = a$spec_value$arg_range
        avail = np - k + 1L
        if(avail <= 0) next   # no token: use the default / mandatory check

        # enough tokens are kept back for the positionals that come after, so
        # that "a#{} b#" gives a = head and b = tail
        reserved = if(j < n) sum(mins[(j + 1):n]) else 0
        fixed = is.character(rng) || rng[1] == rng[2]
        take = if(fixed) mins[j] else avail - reserved
        mx = if(is.character(rng)) mins[j] else rng[2]
        if(take > mx) take = mx
        if(take > avail || take < mins[j]) {
            stop_wrap("Insufficient positional arguments for '", a$arg_name[1],
                      "': expected at least ", mins[j], ", got ", avail, ".")
        }

        vals = positional[k:(k + take - 1)]
        if(is.character(rng)) {
            # "a=1 b=2" or plain values in declaration order
            assign_named_vector(a, vals, value_sep = value_sep, positional = TRUE)
        } else {
            a$value = convert_value(vals, a$spec_value$arg_mode, name = a$arg_name[1],
                                    expand_range = TRUE)
        }
        k = k + take
    }

    if(k <= np) {
        stop_wrap("Too many positional arguments: ", paste(positional[k:np], collapse = " "))
    }
    invisible(NULL)
}


# ============================================================
# Final validation (ranges + mandatory)
# ============================================================

# check that a default value matches the specification format
check_default_type = function(d, mode, name) {
    type_word = c("i" = "integer", "f" = "numeric", "s" = "character",
                  "l" = "logical")[[mode]]
    ok = TRUE
    if(mode %in% c("i", "f")) {
        ok = is.numeric(d)
    } else if(mode == "s") {
        ok = is.character(d)
    }
    if(!ok) {
        stop_wrap("The default of '", name, "' should be ", type_word, ".")
    }
    invisible(NULL)
}

check_default_format = function(a) {
    if(!a$has_default || is.null(a$default)) return(invisible(NULL))
    sv = a$spec_value
    type = sv$arg_type
    mode = sv$arg_mode
    d = a$default

    if(type == "$" && mode == "l") return(invisible(NULL))

    if(type == "$") {
        if(length(d) != 1) {
            stop_wrap("The default of '", a$arg_name[1], "' should be a scalar (length 1).")
        }
        check_default_type(d, mode, a$arg_name[1])
        return(invisible(NULL))
    }

    if(type %in% c("@", "#") && is.character(sv$arg_range)) {
        # fixed-key named vector
        if(!(is.atomic(d) && is.vector(d))) {
            stop_wrap("The default of '", a$arg_name[1], "' should be an atomic vector.")
        }
        if(is.null(names(d))) {
            stop_wrap("The default of '", a$arg_name[1], "' should be a named vector with keys: ",
                      paste(sv$arg_range, collapse = ", "), ".")
        }
        keys = sv$arg_range
        alias = attr(keys, "alias")
        allowed = c(keys, if(!is.null(alias)) names(alias))
        for(k in names(d)) {
            if(!k %in% allowed) {
                stop_wrap("Unknown key '", k, "' in the default of '", a$arg_name[1], "'.")
            }
        }
        check_default_type(d, mode, a$arg_name[1])
        return(invisible(NULL))
    }

    if(type == "@") {
        if(!(is.atomic(d) && is.vector(d))) {
            stop_wrap("The default of '", a$arg_name[1], "' should be an atomic vector.")
        }
        check_default_type(d, mode, a$arg_name[1])
        return(invisible(NULL))
    }

    if(type == "%") {
        if(!is.list(d) || is.null(names(d))) {
            stop_wrap("The default of '", a$arg_name[1], "' should be a named list.")
        }
        return(invisible(NULL))
    }

    invisible(NULL)
}


validate_all = function(arguments) {
    for(a in arguments) {
        if(a$arg_name[1] %in% DEFAULT_ARGUMENTS) next
        sv = a$spec_value
        type = sv$arg_type
        mode = sv$arg_mode

        check_default_format(a)

        if(isTRUE(sv$counting)) {
            # a counting option always has an integer value, starting at 0
            if(is.null(a$value)) a$value = a$default
            next
        }

        if(type == "$" && mode == "l") {
            # logical arguments always have a value (FALSE or the negatable default)
            if(is.null(a$value)) a$value = a$default
            next
        }

        if(type == "%") {
            if(is.null(a$value)) {
                if(a$is_mandatory) {
                    stop_wrap("Argument '", a$arg_name[1], "' is mandatory.")
                }
                next
            }
            # merge default values for keys not specified on the command line
            if(a$has_default && is.list(a$default)) {
                old_nm = setdiff(names(a$default), names(a$value))
                if(length(old_nm)) {
                    a$value = c(a$value, a$default[old_nm])
                }
            }
            # declared sub-arguments are required; a logical one defaults to
            # FALSE, a counting one to 0, and "?" makes one optional
            for(sub in sv$arg_sub) {
                nm = sub$arg_name[1]
                if(!nm %in% names(a$value)) {
                    if(isTRUE(sub$counting)) {
                        a$value[[nm]] = 0L
                    } else if(sub$arg_type == "$" && sub$arg_mode == "l") {
                        a$value[[nm]] = FALSE
                    } else if(!isTRUE(sub$optional)) {
                        stop_wrap("Missing value for sub-argument '", nm, "' of option '",
                                  a$arg_name[1], "'.")
                    }
                }
            }
            # validate sub-argument ranges
            for(sub in sv$arg_sub) {
                v = a$value[[sub$arg_name[1]]]
                if(!is.null(v) && sub$arg_type %in% c("@", "#")) {
                    check_range(v, sub$arg_range, sub$arg_type, a$arg_name[1])
                }
            }
            next
        }

        if(type == "@" && is.character(sv$arg_range)) {
            # fixed-key named vector: every key must be present
            if(is.null(a$value)) {
                if(a$is_mandatory) {
                    stop_wrap("Argument '", a$arg_name[1], "' is mandatory.")
                }
            } else {
                keys = sv$arg_range
                missing = setdiff(keys, names(a$value))
                if(length(missing)) {
                    stop_wrap("Missing value(s) for key(s) '", paste(missing, collapse = "', '"),
                              "' of option '", a$arg_name[1], "'.")
                }
            }
            next
        }

        if(is.null(a$value)) {
            if(a$is_mandatory) {
                stop_wrap("Argument '", a$arg_name[1], "' is mandatory.")
            }
        } else {
            check_range(a$value, sv$arg_range, type, a$arg_name[1])
        }
    }
    invisible(NULL)
}


check_range = function(v, rng, type, name) {
    if(type == "$") {
        if(length(v) > 1) stop_wrap("Only a single value is allowed for '", name, "'.")
        return(invisible(NULL))
    }

    if(is.numeric(rng) && length(rng) == 2) {
        n = length(v)
        if(n < rng[1]) {
            stop_wrap("Insufficient number of values for '", name, "': expected at least ",
                      rng[1], ", got ", n, ".")
        }
        if(n > rng[2]) {
            stop_wrap("Too many values for '", name, "': expected at most ", rng[2], ", got ", n, ".")
        }
    }
    invisible(NULL)
}


# ============================================================
# Export values
# ============================================================

export_to_env = function(arguments, envir = parent.frame()) {
    for(a in arguments) {
        if(a$arg_name[1] %in% DEFAULT_ARGUMENTS) next
        nm = a$arg_name[1]
        # an omitted optional argument is exported as NULL, so that is.null(vcf)
        # works without an exists() check
        val = if(is.null(a$value)) a$default else a$value
        assign(nm, val, envir = envir)
    }
    invisible(NULL)
}


# report a parse/validation error: the error message, a blank line, then the
# full help message. Only used when the script runs from the command line.
report_error = function(err, arguments, spec_info, help_head, help_foot, help_style) {
    cat(bold(red(paste0("Error: ", err, "\n"))), file = stderr())
    cat("\n", file = stderr())
    print_help_msg(arguments, file = stderr(), head = help_head, foot = help_foot,
        template = spec_info$template,
        style = help_style, opt_group = spec_info$opt_group,
        opt_group_desc = spec_info$opt_group_desc)
    q(save = "no", status = 127)
}


# split a command line string on whitespace, honouring single and double quotes
# (the quotes are removed, so that "--foo 'a b'" gives one token "a b")
split_argv = function(str) {
    if(!nzchar(str)) return(character(0))
    chars = strsplit(str, "")[[1]]
    tokens = character(0)
    cur = ""
    quote = ""
    for(ch in chars) {
        if(nzchar(quote)) {
            if(ch == quote) {
                quote = ""
            } else {
                cur = paste0(cur, ch)
            }
        } else if(ch == "'" || ch == "\"") {
            quote = ch
        } else if(ch == " " || ch == "\t" || ch == "\n") {
            if(nzchar(cur)) {
                tokens = c(tokens, cur)
                cur = ""
            }
        } else {
            cur = paste0(cur, ch)
        }
    }
    if(nzchar(cur)) tokens = c(tokens, cur)
    tokens
}


# "--version": the VERSION of the script and the version of R it runs on; the
# version of argitect itself is not relevant to the script
print_version_msg = function(envir, file = stdout()) {
    v = NULL
    for(nm in c("version", "VERSION")) {
        if(exists(nm, envir = envir, inherits = FALSE)) {
            x = get(nm, envir = envir, inherits = FALSE)
            if(!is.logical(x)) {
                v = x
                break
            }
        }
    }
    if(is.null(v)) {
        cat("No version found in the script", file = file)
    } else {
        cat(as.character(v), file = file)
    }
    cat(", under R ", as.character(getRversion()), "\n", sep = "", file = file)
}

# rewrite a deprecated option name to its replacement, warning each time; the
# old name is only listed in `deprecated` and shares the specification of the
# new option
rewrite_deprecated = function(argv, deprecated, arguments) {
    if(length(deprecated) == 0) return(list(argv = argv, used = FALSE))
    if(is.null(names(deprecated)) || any(!nzchar(names(deprecated)))) {
        stop_wrap("`deprecated` should be a named list, e.g. list(old = \"new\").")
    }
    for(old in names(deprecated)) {
        new = deprecated[[old]]
        if(!new %in% names(arguments)) {
            stop_wrap("`deprecated` maps '", old, "' to '", new,
                      "', which is not an argument.")
        }
        if(old %in% names(arguments)) {
            stop_wrap("`deprecated` names '", old, "', which is also declared in ",
                      "the specification. Declare only '", new, "'; '", old,
                      "' is then accepted as a deprecated alias of it.")
        }
    }
    used = FALSE
    for(i in seq_along(argv)) {
        tok = argv[i]
        if(!startsWith(tok, "-")) next
        for(old in names(deprecated)) {
            new = deprecated[[old]]
            n = nchar(old)
            hit = identical(tok, paste0("--", old)) ||
                  startsWith(tok, paste0("--", old, "="))
            if(!hit && n == 1) {
                hit = identical(tok, paste0("-", old)) ||
                      startsWith(tok, paste0("-", old, "="))
            }
            if(!hit) next
            argv[i] = if(identical(tok, paste0("--", old)) || identical(tok, paste0("-", old))) {
                paste0("--", gsub("_", "-", new))
            } else {
                paste0("--", gsub("_", "-", new), substring(tok, n + 3))
            }
            warning_wrap("Option '", sub("=.*$", "", tok), "' is deprecated, use '--",
                         gsub("_", "-", new), "' instead.")
            used = TRUE
            break
        }
    }
    list(argv = argv, used = used)
}


# ============================================================
# Values from system environment variables
# ============================================================
#
# A command-line argument that is not given on the command line (and no
# configuration file was used) is looked up among the system environment
# variables as <env_prefix><NAME>, with argitect_options("env_prefix")
# defaulting to "ARGITECT_". The lookup ignores the case of the variable name
# and of the "ignore_case" setting of argitect_options("config"). An argument
# is only taken from the system environment when the variable actually exists.

# name of the environment variable of an argument
env_variable_name = function(name, prefix = argitect_options("env_prefix")) {
    paste0(prefix, toupper(gsub("[.]", "_", name)))
}

# is the environment variable of <name> set?
env_value = function(name, vars = Sys.getenv(), keys = toupper(names(vars)),
                     prefix = argitect_options("env_prefix")) {
    key = toupper(env_variable_name(name, prefix))
    i = match(key, keys)
    if(is.na(i)) return(NULL)
    v = vars[i]
    if(!nzchar(v)) return(NULL)
    v
}

# "true"/"yes"/"1"/"on" -> TRUE, "false"/"no"/"0"/"off" -> FALSE
env_logical = function(v, name, prefix = argitect_options("env_prefix")) {
    x = tolower(trimws(v))
    if(x %in% c("true", "t", "yes", "y", "1", "on")) return(TRUE)
    if(x %in% c("false", "f", "no", "n", "0", "off")) return(FALSE)
    stop_wrap("Environment variable '", env_variable_name(name, prefix),
              "' should be TRUE or FALSE (got '", v, "').")
}

# separator of "key=value" pairs: the first one for which every part contains "="
# split "key=value" pairs, also on whitespace
split_keyed = function(v, sep) {
    parts = if(identical(sep, " ")) {
        strsplit(v, "\\s+")[[1]]
    } else {
        strsplit(v, sep, fixed = TRUE)[[1]]
    }
    parts = trimws(parts)
    parts[nzchar(parts)]
}

# detect the separator of "key=value" pairs in a system environment variable;
# when the sub-argument names are known (a hash with declared sub-arguments), a
# part may also be a bare logical or counting name, which lets "a=1;verbose"
# work even though "verbose" has no "="
detect_keyed_sep = function(v, subs = NULL) {
    is_bare_switch = function(nm) {
        if(!length(subs)) return(FALSE)
        for(s in subs) {
            if(nm %in% s$arg_name) {
                return(isTRUE(s$counting) ||
                       (s$arg_type == "$" && s$arg_mode == "l"))
            }
        }
        base = sub("^(no-|not-)", "", nm)
        if(!identical(base, nm)) return(is_bare_switch(base))
        FALSE
    }
    # a hash that declares a positional ("#") sub-argument also accepts bare
    # values among the pairs, e.g. "1,2 y=a"
    has_positional = any(vapply(subs, function(s) identical(s$arg_type, "#"), logical(1)))
    is_pair = function(part) {
        if(length(subs) == 0) return(grepl("=", part, fixed = TRUE))
        if(grepl("=", part, fixed = TRUE)) {
            key = sub("=.*$", "", part)
            return(any(vapply(subs, function(s) key %in% s$arg_name, logical(1))))
        }
        has_positional || is_bare_switch(part)
    }
    for(s in c(",", ";", "|", "/", " ")) {
        parts = split_keyed(v, s)
        if(length(parts) >= 2 && all(vapply(parts, is_pair, logical(1)))) return(s)
    }
    NULL
}

# split an environment value like a vector, using the same separator detection
env_split = function(v, mode, rng, value_sep = "auto") {
    sep = value_sep
    if(identical(sep, "auto")) sep = detect_value_sep(v, mode, rng)
    if(is.null(sep)) return(trimws(v))
    parts = trimws(strsplit(v, sep, fixed = TRUE)[[1]])
    parts[nzchar(parts)]
}

# turn one environment value into command-line tokens for that argument
env_tokens = function(a, v, value_sep = ",", prefix = argitect_options("env_prefix")) {
    nm = gsub("_", "-", a$arg_name[1])
    sv = a$spec_value
    type = sv$arg_type
    mode = sv$arg_mode

    if(type == "$" && mode == "l") {
        b = env_logical(v, a$arg_name[1], prefix = prefix)
        if(!b && !isTRUE(sv$negatable)) return(character(0))
        return(paste0("--", if(b) "" else "no-", nm))
    }
    if(type == "$") {
        return(c(paste0("--", nm), trimws(v)))
    }
    # hash and fixed-key vector values are "key=value" pairs, so the separator
    # is detected from the pairs rather than from the value type
    keyed = identical(type, "%") || (identical(type, "@") && is.character(sv$arg_range))
    sep = value_sep
    if(identical(sep, "auto")) {
        sep = if(keyed) {
            detect_keyed_sep(v, if(identical(type, "%")) sv$arg_sub else NULL)
        } else {
            detect_value_sep(v, mode, sv$arg_range)
        }
    }
    if(is.null(sep)) return(c(paste0("--", nm), trimws(v)))
    c(paste0("--", nm), split_keyed(v, sep))
}

# fill the arguments that were not given on the command line from the
# environment; values from the environment go through the normal parser
apply_env_options = function(arguments, value_sep = ",", prefix = NULL) {
    if(is.null(prefix)) prefix = argitect_options("env_prefix")
    vars = Sys.getenv()
    if(!length(vars)) return(invisible(NULL))
    keys = toupper(names(vars))

    tokens = character(0)
    for(a in arguments) {
        nm = a$arg_name[1]
        if(nm %in% DEFAULT_ARGUMENTS) next
        if(!is.null(a$value)) next          # the command line wins
        v = env_value(nm, vars, keys, prefix = prefix)
        if(is.null(v)) next

        # a positional argument is never written as "--name" on the command
        # line, so its value is assigned directly; the variable name refers to
        # the argument explicitly
        if(identical(a$spec_value$arg_type, "#")) {
            sv = a$spec_value
            parts = env_split(v, sv$arg_mode, sv$arg_range, value_sep = value_sep)
            if(!length(parts)) next
            val = convert_value(parts, sv$arg_mode, name = nm)
            if(is.character(sv$arg_range)) {
                names(val) = sv$arg_range[seq_along(val)]
            }
            a$value = val
            a$given = TRUE
            next
        }

        tokens = c(tokens, env_tokens(a, v, value_sep = value_sep, prefix = prefix))
    }
    if(length(tokens)) parse_argv(arguments, tokens, value_sep = value_sep)
    invisible(NULL)
}
