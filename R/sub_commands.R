
# ============================================================
# Sub-command dispatch
# ============================================================

#' Setting sub commands
#'
#' Dispatches to an external R script based on the first command-line
#' argument. The remaining command-line arguments are passed to the selected
#' script.
#'
#' @param ... Specification of commands.
#' @param help_head Head of the help message.
#' @param help_foot Foot of the help message.
#' @param argv_str A string containing command-line arguments. Only for
#'   testing purposes.
#' @param options Options of the parent script, as a vector of
#'   specification/description pairs like the specification of [`argitect()`],
#'   e.g. `c("config=s?", "Configuration file.", "verbose!", "Print messages.")`.
#'   In a help template an option may be declared as `<.opt config=s?>`
#'   followed by its description, and then `options` can be left out; an option
#'   declared in both places is not duplicated.
#'   Only scalar options are allowed (`name=s`, `name=i`, `name=f`, `name!`, ...),
#'   so that the position of the sub-command on the command line is unambiguous:
#'   the parent options are everything before the first token that is not one of
#'   them; `--help` and `--version` are always among them, so the parent help
#'   always has an `Options` section. They may be given either before the command
#'   (`main.R --config c.yml run --x 1`) or, after the terminator, at the end of
#'   the command line (`main.R run --x 1 -- --config c.yml`); everything from the
#'   terminator on belongs to the master script. Their values are exported to
#'   the calling environment and passed to `before` and `after`. The parent help
#'   shows them in the style of `argitect_options("help_style")`, like the help
#'   of a sub-script, and the usage line shows both positions.
#' @param before A function of one argument, called with the values of the
#'   parent options just before the sub-script is run, which is the place to set
#'   up the environment (`setwd()`, `Sys.setenv()`, `options()`, ...).
#' @param after A function of one argument, called with the values of the parent
#'   options after the sub-script has finished (also when it fails).
#'
#' @details
#' ## Options of the parent script
#'
#' A script that only dispatches sub-commands often needs a few options of its
#' own, e.g. to configure the environment of the sub-scripts. They are given by
#' `options`, which are parsed from the tokens **before** the sub-command:
#'
#' ```r
#' sub_commands(
#'     "run.R",  "Run the analysis.",
#'     "plot.R", "Draw the plots.",
#'     options = c("config=s?", "Configuration file.", "verbose!", "Print messages."),
#'     before = function(values) {
#'         if(!is.null(values$config)) Sys.setenv(PIPELINE_CONFIG = values$config)
#'         if(isTRUE(values$verbose)) options(argitect.verbose = TRUE)
#'     }
#' )
#' ```
#'
#' `Rscript main.R --config conf.yml --verbose run --in a.txt` then gives the
#' sub-script `run.R` the arguments `--in a.txt`, while the parent script sees
#' `config = "conf.yml"` and `verbose = TRUE`. The same options may be put at the
#' end of the command line instead, after `--`:
#'
#' ```
#' Rscript main.R run --in a.txt -- --config conf.yml --verbose
#' ```
#'
#' which is convenient when the sub-script has many arguments. Since `--help` and
#' `--version` are always there, the usage line always reads
#'
#' ```
#' Usage: Rscript main.R [options] [command] [options for commands]
#'        Rscript main.R [command] [options for commands] [-- [options]]
#' ```
#'
#' and the `Options` section of the help message always lists the two of them
#' (`-h` and `-v`), after the options given by `options`. The short names are
#' given explicitly (`"help|h"` and `"version|v"`), so `-h` and `-v` always mean
#' help and version, whatever the other options are called; an option such as
#' `"verbose+"` therefore gets no short name of its own, and is counted with
#' `--verbose --verbose` (or `--verbose=3`, or `-q3` with
#' `"verbose|q+"`). Since the sub-script is sourced in
#' the same session, whatever `before()` sets up (working directory, environment
#' variables, options) is visible to it.
#'
#' ## Where the sub-scripts are looked up
#'
#' A relative path of a sub-script is first resolved against the working
#' directory. When it does not exist there, it is looked up next to the main
#' script, so that `Rscript path/to/main.R` and the wrapper written by
#' `@wrapper` work from any directory. The wrapper itself calls the main script
#' with the path it was given on the command line (not an absolute one).
#'
#' The specification can be one of the following:
#'
#' 1. A vector with length a multiple of two: `(script path, description, ...)`.
#' 2. A vector with length a multiple of three:
#'    `(command, script path, description, ...)`.
#' 3. A single string template where commands are marked by the template tag
#'    (default `<CODE>`, see `argitect_options("template_tag")`), e.g.
#'    `<cmd=cmd1.R>  Description of cmd1.`, or explicitly as
#'    `<.sub cmd=cmd1.R>` (both are equivalent), and an option of the parent
#'    script as `<.opt config=s?>` followed by its description, which also
#'    declares it, so that `options` can be omitted. An option
#'    of the parent script (given by `options`) is marked as `<.opt config=s?>`
#'    — the dot tells the option markers apart from the command markers, since
#'    both are written as `<...>`, and the text after the marker is its
#'    description. `<.options>` on a line of its own is replaced by the whole
#'    option block, in the style of `argitect_options("help_style")`.
#'
#' For more details, please refer to the vignette.
#'
#' @return Invisible `NULL`.
#'
#' @examples
#' d = tempfile("argitect_sub_")
#' dir.create(d)
#' writeLines(c(
#'     'library(argitect)',
#'     'argitect("x=i", "X.")',
#'     'cat("x =", x, "\n")'
#' ), file.path(d, "cmd1.R"))
#' writeLines(c(
#'     'library(argitect)',
#'     'argitect("y=s", "Y.")',
#'     'cat("y =", y, "\n")'
#' ), file.path(d, "cmd2.R"))
#' sub_commands(
#'     file.path(d, "cmd1.R"), "First command",
#'     file.path(d, "cmd2.R"), "Second command",
#'     argv_str = "cmd1 --x 5")
#'
#' @export
sub_commands = function(..., help_head = NULL, help_foot = NULL, argv_str = NULL,
                        options = NULL, before = NULL, after = NULL) {

    # make local variables of the calling frame visible to "{{ ... }}"
    old_glue_envir = .argitect_ctx$glue_envir
    .argitect_ctx$glue_envir = parent.frame()
    on.exit({ .argitect_ctx$glue_envir = old_glue_envir }, add = TRUE)

    IS_UNDER_COMMAND_LINE = !is.null(get_scriptname())

    if(is.null(argv_str)) {
        argv_str = argitect_options("__argv_str__")
    }

    OUT = if(IS_UNDER_COMMAND_LINE || is.null(argv_str)) stderr() else stdout()

    spec_info = parse_sub_commands_spec(list(...))
    spec_info$spec[, "script"] = resolve_sub_script(spec_info$spec[, "script"])

    # the parent-level options; they are parsed after the directives and --help.
    # They may also be declared in a help template, as "<.opt config=s?>  ..."
    options = add_template_options(options, spec_info$template)

    # --help and --version are always there, so the help message of the parent
    # script always has an Options section
    parent_arguments = build_parent_options(options, envir = parent.frame())
    parent_values = NULL

    script_name = get_scriptname()
    if(is.null(script_name)) script_name = "foo.R" else script_name = basename(script_name)

    if(is.null(argv_str)) {
        ARGV = commandArgs(TRUE)
    } else {
        ARGV = strsplit(argv_str, "\\s+")[[1]]
        if(length(ARGV) == 1 && ARGV[1] == "") ARGV = character(0)
    }

    # the only directive of the parent script is "@wrapper[=file]": the other
    # directives belong to the sub-scripts, which support all of them
    wrapper_target = NULL
    keep = rep(TRUE, length(ARGV))
    for(i in seq_along(ARGV)) {
        tok = ARGV[i]
        if(!grepl("^@[A-Za-z_]", tok)) next
        m = regmatches(tok, regexec("^@([A-Za-z_]+)(=(.*))?$", tok))[[1]]
        if(length(m) == 0) next
        if(!identical(resolve_directive(m[2]), "wrapper")) {
            msg = paste0("Only '@wrapper' is supported for the parent script; ",
                "the other directives are given to the sub-script.")
            if(IS_UNDER_COMMAND_LINE) {
                cat(bold(red(paste0("Error: ", msg, "\n"))), file = OUT)
                print_help_msg_sub_commands(spec_info, file = OUT, script_name = script_name,
                    head = help_head, foot = help_foot, parent_arguments = parent_arguments)
                q(save = "no", status = 127)
            } else {
                stop_wrap(msg)
            }
        }
        keep[i] = FALSE
        wrapper_target = if(grepl("=", tok, fixed = TRUE)) m[4] else "stdout"
    }
    ARGV = ARGV[keep]

    if(!is.null(wrapper_target)) {
        if(!nzchar(wrapper_target)) wrapper_target = "stdout"
        write_target(template_wrapper(NULL), wrapper_target)
        if(.Platform$OS.type != "windows" && !wrapper_target %in% STDOUT_TARGETS) {
            Sys.chmod(wrapper_target, "0755")
        }
        if(IS_UNDER_COMMAND_LINE) {
            q(save = "no", status = 0)
        } else {
            return(invisible(NULL))
        }
    }

    # --help (same as giving no argument) and --version are supported on the
    # parent script level
    if(length(ARGV) == 0 || ARGV[1] %in% c("--help", "-h")) {
        print_help_msg_sub_commands(spec_info, file = stdout(), script_name = script_name,
            head = help_head, foot = help_foot, parent_arguments = parent_arguments)
        if(IS_UNDER_COMMAND_LINE) {
            q(save = "no", status = 0)
        } else {
            return(invisible(NULL))
        }
    }

    if(ARGV[1] %in% c("--version", "-v")) {
        print_version_msg(parent.frame(), file = stdout())
        if(IS_UNDER_COMMAND_LINE) {
            q(save = "no", status = 0)
        } else {
            return(invisible(NULL))
        }
    }

    # parent-level options: only scalar options are allowed, so that the
    # position of the sub-command is easy to find (the first token that is not
    # one of them)
    {
        rest = character(0)
        err = NULL
        tryCatch({
            rest = parse_argv(parent_arguments, ARGV,
                              value_sep = argitect_options("value_sep"),
                              stop_at_positional = TRUE)

            # the options of the master script may also be given at the end of
            # the command line, after the terminator: everything from "--" on
            # belongs to the master script, not to the sub-script
            end_marker = argitect_options("end_of_options")
            if(nzchar(end_marker) && length(rest) > 1) {
                k = which(rest[-1] == end_marker)[1]
                if(!is.na(k)) {
                    tail_args = if(k + 2 <= length(rest)) rest[(k + 2):length(rest)] else character(0)
                    rest = rest[seq_len(k + 1)]     # the command and its own arguments
                    if(length(tail_args)) {
                        parse_argv(parent_arguments, tail_args,
                                   value_sep = argitect_options("value_sep"))
                    }
                }
            }
            validate_all(parent_arguments)
        }, error = function(e) err <<- conditionMessage(e))
        if(!is.null(err)) {
            if(IS_UNDER_COMMAND_LINE) {
                cat(bold(red(paste0("Error: ", err, "\n"))), file = OUT)
                print_help_msg_sub_commands(spec_info, file = OUT, script_name = script_name,
                    head = help_head, foot = help_foot, parent_arguments = parent_arguments)
                q(save = "no", status = 127)
            } else {
                stop_wrap(err)
            }
        }

        parent_values = new_option_values(
            lapply(parent_arguments, function(a) if(is.null(a$value)) a$default else a$value),
            parent_arguments)
        export_to_env(parent_arguments, envir = parent.frame())
        ARGV = rest
    }


    cmd = ARGV[1]
    ARGV_string = paste(ARGV[-1], collapse = " ")

    if(grepl("^-", cmd)) {
        if(IS_UNDER_COMMAND_LINE) {
            cat(bold(red(paste0("Error: a command should be specified.\n"))), file = OUT)
            print_help_msg_sub_commands(spec_info, file = OUT, script_name = script_name,
                head = help_head, foot = help_foot, parent_arguments = parent_arguments)
            q(save = "no", status = 127)
        } else {
            stop_wrap("a command should be specified.")
        }
    }

    if(!cmd %in% spec_info$all_commands) {
        if(IS_UNDER_COMMAND_LINE) {
            cat(bold(red(paste0("Error: wrong command: ", cmd, ".\n"))), file = OUT)
            print_help_msg_sub_commands(spec_info, file = OUT, script_name = script_name,
                head = help_head, foot = help_foot, parent_arguments = parent_arguments)
            q(save = "no", status = 127)
        } else {
            stop_wrap("wrong command: ", cmd, ".")
        }
    }

    script = spec_info$spec[spec_info$spec[, 1] == cmd, 2]
    if(!all(file.exists(script))) {
        stop_wrap("Script '", script[which(!file.exists(script))[1]],
                  "' for command '", cmd, "' does not exist.")
    }
    argitect_options("__prefix__" = paste0("Rscript ", script_name, " ", cmd))
    on.exit(argitect_options("__prefix__" = NULL), add = TRUE)

    if(!is.null(parent_values) && !is.null(before)) before(parent_values)
    if(!is.null(parent_values) && !is.null(after)) {
        on.exit(if(!is.null(after)) after(parent_values), add = TRUE)
    }

    source_script(script, argv_str = ARGV_string)
}


# the parent-level options of sub_commands(): scalar options only
# the options declared in a help template: a line holding "<.opt spec>" defines
# one option, and the text after the marker is its description
parse_template_options = function(template) {
    tag = argitect_options("template_tag")
    text = normalize_template_codes(template, ".sub")
    lines = strsplit(text, "\n")[[1]]
    out = character(0)
    for(ln in lines) {
        lt = find_code(tag, ln)
        if(length(lt$template) == 0) next
        code = lt$code[1]
        if(!grepl("^\\.opt[[:space:]]+", code)) next
        spec = trimws(sub("^\\.opt[[:space:]]+", "", code))
        desc = trimws(sub(lt$template[1], "", ln, fixed = TRUE))
        out = c(out, spec, desc)
    }
    out
}

# merge the options of a help template into the `options` argument; an option
# that is already declared there is left alone
add_template_options = function(options, template) {
    if(is.null(template)) return(options)
    tpl_opts = parse_template_options(template)
    if(length(tpl_opts) == 0) return(options)

    existing = if(length(options)) {
        unlist(lapply(options[seq(1, length(options), by = 2)], function(s) spec_names(s)[1]))
    } else character(0)
    for(k in seq(1, length(tpl_opts), by = 2)) {
        if(spec_names(tpl_opts[k])[1] %in% existing) next
        options = c(options, tpl_opts[k], tpl_opts[k + 1])
        existing = c(existing, spec_names(tpl_opts[k])[1])
    }
    options
}

build_parent_options = function(options, envir = parent.frame()) {
    if(length(options) == 0) {
        options = character(0)
    }
    if(!is.character(options) || length(options) %% 2 != 0) {
        stop_wrap("`options` should be a vector of specification/description pairs, ",
                  "e.g. c(\"config=s\", \"Configuration file.\").")
    }
    spec_info = parse_specification(list(options))
    arguments = list()
    for(i in seq_len(nrow(spec_info$spec))) {
        a = SingleArgument(spec = spec_info$spec[i, 1], desc = spec_info$spec[i, 2],
                           envir = envir)
        sv = a$spec_value
        if(!identical(sv$arg_type, "$")) {
            stop_wrap("Only a scalar option (e.g. \"config=s\") is allowed for the ",
                      "parent script, not '", spec_info$spec[i, 1], "'.")
        }
        arguments[[a$arg_name[1]]] = a
    }

    # the two default options of the parent script. Their short names are given
    # explicitly, so that "-h" and "-v" always mean help and version, whatever
    # the names of the other options are
    if(!"help" %in% names(arguments)) {
        arguments$help = suppressWarnings(
            SingleArgument(spec = "help|h", desc = "Print help message and exit.", envir = envir))
    }
    if(!"version" %in% names(arguments)) {
        arguments$version = suppressWarnings(
            SingleArgument(spec = "version|v", desc = "Print version information and exit.", envir = envir))
    }
    add_short_flags(arguments)
}


# a template code is either "script" or "command=script". A script path may
# itself contain "=" (or other special characters), so "=" is only treated as
# the command/script separator when the part before it is a valid command name.
split_cmd_script = function(code) {
    eq = regexpr("=", code, fixed = TRUE)[1]
    if(eq > 0) {
        cmd = substr(code, 1, eq - 1)
        if(grepl("^[A-Za-z0-9._-]+$", cmd)) {
            return(c(cmd, substr(code, eq + 1, nchar(code))))
        }
    }
    c(gsub("\\.[^.]*$", "", basename(code)), code)
}

# the title of a section marker. A section marker can be written either as
# "(----, ----, title)" or as "(----, title, ----)", so the title is the first
# non-separator value among the second and third columns.
section_title = function(row) {
    for(k in c(2, 3)) {
        v = row[k]
        if(nzchar(v) && !grepl("^[-=+#%]*$", v)) return(v)
    }
    ""
}

# error about script paths in the specification that do not exist
# resolve the path of a sub-script: as given (relative to the working
# directory) or, when that does not exist, relative to the directory of the main
# script, so that a wrapper script can be run from any directory
resolve_sub_script = function(path) {
    main = tryCatch(get_scriptname(), error = function(e) NULL)
    vapply(path, function(p) {
        if(length(p) != 1 || is.na(p) || !nzchar(p)) return(p)
        if(file.exists(p)) return(p)
        if(grepl("^(/|~|[A-Za-z]:)", p)) return(p)
        if(is.null(main)) return(p)
        cand = file.path(dirname(main), p)
        if(file.exists(cand)) return(cand)
        p
    }, character(1), USE.NAMES = FALSE)
}

check_missing_scripts = function(spec) {
    l_group = grepl("^[-=+#%]*$", spec[, 1])
    scripts = resolve_sub_script(spec[!l_group, 2])
    missing = scripts[!file.exists(scripts)]
    if(length(missing)) {
        stop_wrap("Script path(s) do not exist: ", paste(missing, collapse = ", "), ".")
    }
    invisible(NULL)
}

parse_sub_commands_spec = function(spec_list) {
    if(length(spec_list) == 1) {
        spec = spec_list[[1]]
    } else {
        spec = unlist(spec_list, use.names = FALSE)
    }

    template = NULL

    if(is.matrix(spec)) {
        if(ncol(spec) == 2) {
            l_group = grepl("^[-=+#%]*$", spec[, 1])
            if(!all(file.exists(spec[!l_group, 1]))) {
                stop_wrap("The specification is set as a two-column matrix. The first column should be paths of the scripts.")
            }
            cmd = gsub("\\.[^.]*$", "", basename(spec[, 1]))
            spec = cbind(command = cmd, script = spec[, 1], description = spec[, 2])
        } else if(ncol(spec) == 3) {
            l_group = grepl("^[-=+#%]*$", spec[, 1])
            if(!all(file.exists(spec[!l_group, 2]))) {
                stop_wrap("The specification is set as a three-column matrix. The second column should be paths of the scripts.")
            }
            colnames(spec) = c("command", "script", "description")
        } else {
            stop_wrap("If the specification is a matrix, it should be a two-column or three-column matrix.")
        }

    } else if(is.vector(spec)) {
        if(length(spec) == 1) {
            template = spec
            template = sub("^\\n", "", template)
            # "<.sub sub1.R>" is an explicit spelling of "<sub1.R>"
            template = normalize_template_codes(template, ".sub")
            # evaluate "{{ ... }}" chunks before the template is parsed
            template = render_desc(template, .envir = glue_env())
            code = find_code(argitect_options("template_tag"), template)$code
            # "<.options>" and "<.opt CODE>" stand for parent options, not commands
            code = code[code != ".options" & !grepl("^\\.opt\\s", code)]
            lt = lapply(code, split_cmd_script)
            spec = do.call(rbind, lt)
            spec = cbind(spec, description = rep("", nrow(spec)))
            colnames(spec) = c("command", "script", "description")

            # a spec written without the "<.opt ...>" wrapper looks like a
            # command whose script does not exist; point at the right marker
            miss = !file.exists(spec[, "script"])
            if(any(miss)) {
                c1 = code[miss][1]
                if(grepl("=", c1, fixed = TRUE)) {
                    stop_wrap("Cannot use '<", c1, ">' as a sub-command in the help ",
                              "template: script path(s) do not exist ('",
                              sub("^[^=]*=", "", c1), "'). An option of the parent script ",
                              "is written as '<.opt ", c1, ">'.")
                }
            }
            check_missing_scripts(spec)

        } else if(length(spec) %% 6 == 0) {
            # ambiguous between (script, desc) pairs and (command, script, desc) triples
            l = seq_along(spec) %% 2 == 1
            spec2 = cbind(command = gsub("\\.[^.]*$", "", basename(spec[l])),
                          script = spec[l], description = spec[!l])
            spec3 = cbind(
                command = spec[seq_along(spec) %% 3 == 1],
                script = spec[seq_along(spec) %% 3 == 2],
                description = spec[seq_along(spec) %% 3 == 0])

            # a section marker in the triple form is either "(----, ----, title)"
            # (two consecutive separators) or "(----, title, ----)" (separators
            # two slots apart); both are strong structural hints
            l_sep = grepl("^[-=+#%]*$", spec)
            n_spec = length(spec)
            has_double_sep = n_spec > 1 && any(l_sep[-n_spec] & l_sep[-1])
            has_wrapped_sep = n_spec >= 3 &&
                any(l_sep[1:(n_spec - 2)] & !l_sep[2:(n_spec - 1)] & l_sep[3:n_spec])

            # score each layout: script paths should look like R scripts and
            # exist; sub-command names are short alphanumeric words (a real
            # command name is unlikely to contain spaces or punctuation)
            score_layout = function(sp) {
                l_group = grepl("^[-=+#%]*$", sp[, 1])
                cmd = sp[!l_group, 1]
                scr = sp[!l_group, 2]
                if(length(scr) == 0) return(0)
                score = 0
                if(all(grepl("\\.R$", scr, ignore.case = TRUE))) score = score + 10
                if(all(file.exists(scr))) score = score + 5
                if(all(grepl("^[A-Za-z0-9._-]+$", cmd))) score = score + 4
                score
            }

            score2 = score_layout(spec2)
            score3 = score_layout(spec3)
            if(has_double_sep || has_wrapped_sep) score3 = score3 + 2

            if(score3 > score2) {
                spec = spec3
            } else {
                spec = spec2
            }

            # once the layout is fixed, verify that its scripts exist
            check_missing_scripts(spec)

        } else if(length(spec) %% 2 == 0) {
            l = seq_along(spec) %% 2 == 1
            spec = cbind(command = gsub("\\.[^.]*$", "", basename(spec[l])),
                         script = spec[l], description = spec[!l])
            check_missing_scripts(spec)

        } else if(length(spec) %% 3 == 0) {
            spec = cbind(
                command = spec[seq_along(spec) %% 3 == 1],
                script = spec[seq_along(spec) %% 3 == 2],
                description = spec[seq_along(spec) %% 3 == 0])
            check_missing_scripts(spec)

        } else {
            stop_wrap("The specification is set as a vector. Its length must be a multiple of 2 or 3, or it is a template.")
        }
    } else {
        stop_wrap("Wrong specification.")
    }

    # detect command groups (separator lines)
    l_group = grepl("^[-=+#%]*$", spec[, 1])
    if(any(l_group)) {
        opt_group = list()
        opt_group_desc = NULL
        i_group = 0
        if(!l_group[1]) {
            opt_group[[1]] = numeric(0)
            opt_group_desc = ""
            i_group = 1
        }
        for(i in seq_along(l_group)) {
            if(l_group[i]) {
                i_group = i_group + 1
                opt_group[[i_group]] = numeric(0)
                opt_group_desc = c(opt_group_desc, section_title(spec[i, ]))
            } else {
                opt_group[[i_group]] = c(opt_group[[i_group]], i)
            }
        }
    } else {
        opt_group = list(seq_len(nrow(spec)))
        opt_group_desc = "Commands:"
    }

    if(!is.null(template)) {
        l_group = rep(FALSE, nrow(spec))
    }

    all_commands = spec[!l_group, 1]

    list(spec = spec, template = template, opt_group = opt_group,
         opt_group_desc = opt_group_desc, all_commands = all_commands)
}


print_help_msg_sub_commands = function(spec_info, file = stdout(), script_name = NULL,
    head = NULL, foot = NULL, parent_arguments = NULL, template = NULL) {

    spec = spec_info$spec
    opt_group = spec_info$opt_group
    opt_group_desc = spec_info$opt_group_desc
    template = spec_info$template

    if(is.null(template)) {
        if(is.null(script_name)) {
            script_name = get_scriptname()
            if(is.null(script_name)) script_name = "foo.R" else script_name = basename(script_name)
        }

        if(!is.null(head)) {
            cat(format_text(head, prefix = NULL), file = file)
            cat("\n\n", file = file)
        }

        # "--help" and "--version" are always there, so there are always parent
        # options; they go either before the command or, after "--", at the very
        # end of the command line
        usage = paste0("Usage: Rscript ", script_name,
                   " [options] [command] [options for commands]\n",
                   strrep(" ", nchar("Usage: ")), "Rscript ", script_name,
                   " [command] [options for commands] [-- [options]]\n")
        cat(bold(usage), file = file)
        cat("\n", file = file)

        # the parent-level options come first, in the style of help_style
        if(length(parent_arguments)) {
            cat(bold("Options:"), "\n", sep = "", file = file)
            if(identical(argitect_options("help_style"), "two-column")) {
                print_arg_group_two_columns(parent_arguments,
                    seq_along(parent_arguments), file = file)
            } else {
                for(a in parent_arguments) {
                    hl = strsplit(a$help_line(), "\n")[[1]]
                    hl[1] = cyan(hl[1])
                    cat(paste(hl, collapse = "\n"), "\n", file = file, sep = "")
                }
            }
            cat("\n", file = file)
        }

        for(ig in seq_along(opt_group)) {
            ind = opt_group[[ig]]
            if(!grepl("^\\s*$", opt_group_desc[ig])) {
                cat(bold(format_text(opt_group_desc[ig], prefix = NULL)), file = file)
                cat("\n", file = file)
            }

            if(length(ind) == 0) next

            opt_width = max(nchar(spec[ind, 1]))
            prefix = strrep(" ", opt_width + 6)
            for(i in ind) {
                cat("  ", spec[i, 1], strrep(" ", opt_width - nchar(spec[i, 1])), "    ",
                    file = file, sep = "")
                desc = strwrap(spec[i, 3], width = max(10, 0.9 * help_widths()$total - opt_width - 6))
                if(length(desc) > 1) {
                    desc[-1] = paste0(prefix, desc[-1])
                }
                cat(paste(desc, collapse = "\n"), file = file)
                cat("\n", file = file)
            }
            cat("\n", file = file)
        }

        # the parent script understands only "@wrapper", so it is listed here
        # instead of pointing at "@show_directives"
        cat(bold("Directives:"), "\n", file = file, sep = "")
        cat("  @wrapper[=file]      Write a shell wrapper script.\n", file = file)
        cat("\n", file = file)
        cat(format_text(paste0("Type `Rscript ", script_name,
            " @wrapper=main` to write a shell wrapper script."), prefix = NULL),
            file = file)
        cat("\n", file = file)

        if(!is.null(foot)) {
            cat("\n", file = file)
            cat(format_text(foot, prefix = NULL), file = file)
            cat("\n", file = file)
        }

    } else {
        # "<.sub sub1.R>" is an explicit spelling of "<sub1.R>"
        template = normalize_template_codes(template, ".sub")
        lines = strsplit(template, "\n")[[1]]
        lines2 = NULL
        for(i in seq_along(lines)) {
            if(i == 1) {
                lines2[i] = lines[i]
            } else {
                if(grepl("^\\s{5,}\\w", lines[i], perl = TRUE)) {
                    lines2[length(lines2)] = paste0(lines2[length(lines2)], " ",
                        gsub("^\\s+", "", lines[i]))
                } else {
                    lines2 = c(lines2, lines[i])
                }
            }
        }
        lines = lines2

        # evaluate "{{ ... }}" chunks (e.g. {{ cli_h2("Section") }}) in the template
        lines = render_desc(lines, .envir = glue_env())

        tag = argitect_options("template_tag")
        n_line = length(lines)

        # first tag on each line, and the command name it stands for
        line_cmd = rep(NA_character_, n_line)
        line_tmp = rep(NA_character_, n_line)
        for(i in seq_len(n_line)) {
            lt = find_code(tag, lines[i])
            if(length(lt$template) == 0) next
            if(grepl("^\\.opt\\s", lt$code[1])) {
                # "<.opt arg=i>" is a command-line option of the parent script
                spec_code = sub("^\\.opt\\s+", "", lt$code[1])
                k = which(vapply(parent_arguments, function(a) identical(a$spec, spec_code),
                                 logical(1)))
                if(length(k) == 0) k = which(vapply(parent_arguments,
                    function(a) identical(a$arg_name[1], spec_code), logical(1)))
                if(length(k) == 0) {
                    stop_wrap("Unknown option '<.opt ", spec_code,
                              ">' in the help template; it is not in `options`.")
                }
                line_cmd[i] = template_opt_line(parent_arguments[[k[1]]])
                line_tmp[i] = lt$template[1]
                next
            }
            line_cmd[i] = split_cmd_script(lt$code[1])[1]
            line_tmp[i] = lt$template[1]
        }

        # group lines into sections separated by blank lines
        section = integer(n_line)
        sec = 0L
        for(i in seq_len(n_line)) {
            if(i > 1 && grepl("^\\s*$", lines[i - 1])) sec = sec + 1L
            section[i] = sec
        }

        # a section shares one width: the widest command in it
        sec_width = tapply(nchar(line_cmd[!is.na(line_cmd)]),
                           section[!is.na(line_cmd)], max)

        for(i in seq_len(n_line)) {
            # "<.options>" is replaced by the parent-level options
            if(trimws(lines[i]) == "<.options>") {
                indent = sub("^(\\s*).*$", "\\1", lines[i])
                if(length(parent_arguments)) {
                    if(identical(argitect_options("help_style"), "two-column")) {
                        txt = utils::capture.output(print_arg_group_two_columns(
                            parent_arguments, seq_along(parent_arguments)))
                        cat(paste0(indent, txt, collapse = "\n"), "\n", sep = "", file = file)
                    } else {
                        for(a in parent_arguments) {
                            txt = strsplit(a$help_line(prefix = paste0(indent, "  ")), "\n")[[1]]
                            cat(paste0(indent, txt, collapse = "\n"), "\n", sep = "", file = file)
                        }
                    }
                }
                next
            }
            if(is.na(line_cmd[i])) {
                cat(lines[i], "\n", file = file)
                next
            }
            s = as.character(section[i])
            cmd_width = if(!is.na(sec_width[s])) sec_width[s] else nchar(line_cmd[i])
            prefix = strrep(" ", cmd_width + 6)

            desc = gsub(line_tmp[i], "", lines[[i]], fixed = TRUE)
            desc = gsub("^\\s+", "", desc)

            cmd2 = paste0("  ", line_cmd[i], strrep(" ", max(0, cmd_width - nchar(line_cmd[i]))))
            cat(cmd2, "    ", file = file, sep = "")

            desc = strwrap(desc, width = max(10, 0.9 * help_widths()$total - cmd_width - 6))
            if(length(desc) > 1) {
                desc[-1] = paste0(prefix, desc[-1])
            }
            cat(paste(desc, collapse = "\n"), file = file)
            cat("\n", file = file)
        }
    }
}
