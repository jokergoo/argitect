
# ============================================================
# "@" directives: import / export / template generation
# ============================================================
#
# All of them have the form @name=file, where file is a path or "-"/"stdin"
# (for reading) and "-"/"stdout" (for writing):
#   @import=conf.json         (same as @import_json)
#   @import_yaml=conf.yaml
#   @export=params.json       (same as @export_json)
#   @export_yaml=params.yaml
#   @template_json_schema=schema.json
#   @template_galaxy=tool.xml
#   @template_snakemake=rule.smk
#   @template_nextflow=main.nf

# canonical name, alias, description
DIRECTIVE_INFO = data.frame(
    name = c("import_json", "import_yaml", "export_json", "export_yaml",
             "template_json_schema", "template_nf_core", "template_galaxy",
             "template_snakemake", "template_nextflow", "template_cwl",
             "wrapper", "show_directives", "env"),
    alias = c("import", "", "export", "", "", "", "", "", "", "", "", "show", ""),
    desc = c("Read all parameters from a JSON file.",
             "Read all parameters from a YAML file.",
             "Write the effective parameters as JSON and stop.",
             "Write the effective parameters as YAML and stop.",
             "Write a JSON Schema of the parameters.",
             "Write an nf-core style nextflow_schema.json.",
             "Write a Galaxy tool wrapper.",
             "Write a Snakemake rule skeleton.",
             "Write a Nextflow process skeleton.",
             "Write a Common Workflow Language tool.",
             "Write a shell wrapper script.",
             "Show this message.",
             "Read parameters from environment variables."),
    stringsAsFactors = FALSE
)

# resolve a (possibly abbreviated) directive name; with exact_only = TRUE only
# the full names and the aliases are accepted
resolve_directive = function(nm, exact_only = FALSE) {
    if(nm %in% DIRECTIVE_INFO$name) return(nm)
    i = match(nm, DIRECTIVE_INFO$alias)
    if(!is.na(i) && nzchar(DIRECTIVE_INFO$alias[i])) return(DIRECTIVE_INFO$name[i])
    if(exact_only) return(NULL)
    hit = DIRECTIVE_INFO$name[startsWith(DIRECTIVE_INFO$name, nm)]
    if(length(hit) == 1) return(hit)
    if(length(hit) > 1) {
        stop_wrap("'@", nm, "' is ambiguous, it could be ",
                  paste0("@", hit, collapse = " or "), ".")
    }
    NULL
}

# the help message of the directives
print_directives = function(file = stdout()) {
    cat("Directives\n\n", file = file)
    for(i in seq_len(nrow(DIRECTIVE_INFO))) {
        nm = DIRECTIVE_INFO$name[i]
        al = DIRECTIVE_INFO$alias[i]
        if(nm == "show_directives") {
            lab = "@show_directives"
        } else if(nm == "env") {
            lab = "@env[=prefix]"
        } else if(startsWith(nm, "import")) {
            lab = paste0("@", nm, "=file")
        } else {
            lab = paste0("@", nm, "[=file]")
        }
        if(nzchar(al)) lab = paste0(lab, "  (alias: @", al, ")")
        cat("  ", lab, "\n", sep = "", file = file)
        cat("      ", DIRECTIVE_INFO$desc[i], "\n\n", sep = "", file = file)
    }
    cat("`file` is a path; `-`/`stdin` reads standard input and `-`/`stdout`",
        "\nwrites standard output. An import needs a file, while the export,",
        "\ntemplate and wrapper directives print to the terminal when no file is",
        "\ngiven. A directive without a value ('@export', '@env', '@show') is",
        "\nonly recognised as the last token, and an escaped '\\@export' is a",
        "\nplain string. Names with a value may be abbreviated as long as the",
        "\nabbreviation is unique.\n",
        sep = "", file = file)
    invisible(NULL)
}

STDIN_TARGETS = c("-", "stdin")
STDOUT_TARGETS = c("-", "stdout")

# split the "@" directives off the command line
parse_directives = function(argv) {
    imp = NULL
    exports = list()
    templates = list()
    show = FALSE
    env = FALSE
    env_prefix = NULL
    keep = rep(TRUE, length(argv))

    n = length(argv)
    for(i in seq_along(argv)) {
        tok = argv[i]

        # "\@name" escapes the "@", so that "@export" can be a plain value
        if(startsWith(tok, "\\@")) {
            argv[i] = sub("^\\\\@", "@", tok)
            next
        }

        if(!grepl("^@[A-Za-z_]", tok)) next
        m = regmatches(tok, regexec("^@([A-Za-z_]+)(=(.*))?$", tok))[[1]]
        if(length(m) == 0) next
        nm = m[2]
        has_target = grepl("=", tok, fixed = TRUE)
        target = if(has_target && length(m) >= 4) m[4] else ""

        # a bare "@name" without a value is a directive only when it is the last
        # token and its name exactly matches a directive (or an alias); a value
        # such as "--foo a @export" is therefore unambiguous, and "\@export"
        # forces a literal string
        if(!has_target) {
            if(i < n || is.null(resolve_directive(nm, exact_only = TRUE))) next
        }

        r = resolve_directive(nm)
        if(is.null(r)) {
            if(grepl("^(import|export|template|show)", nm)) {
                stop_wrap("Unknown '@' directive '@", nm, "'. Use '@show_directives'",
                          " to list the available directives.")
            }
            next
        }

        if(!has_target) {
            if(r == "show_directives") {
                keep[i] = FALSE
                show = TRUE
                next
            }
            if(r == "env") {
                keep[i] = FALSE
                env = TRUE
                next
            }
            if(r %in% c("import_json", "import_yaml")) {
                stop_wrap("'@", nm, "=' needs a file, e.g. '@", nm, "=conf.json'.")
            }
            # export, template and wrapper directives print to the terminal
            target = "stdout"
        } else if(!nzchar(target)) {
            stop_wrap("'@", nm, "=' needs a value, e.g. '@", nm, "=file'.")
        }
        keep[i] = FALSE

        if(r %in% c("import_json", "import_yaml")) {
            if(!is.null(imp)) stop_wrap("Only one '@import' directive is allowed.")
            imp = list(type = if(r == "import_yaml") "yaml" else "json", target = target)
        } else if(r %in% c("export_json", "export_yaml")) {
            exports[[length(exports) + 1]] =
                list(type = if(r == "export_yaml") "yaml" else "json", target = target)
        } else if(r == "show_directives") {
            stop_wrap("'@show_directives' does not take a value.")
        } else if(r == "env") {
            env = TRUE
            env_prefix = target
        } else if(identical(r, "wrapper")) {
            templates[[length(templates) + 1]] = list(kind = "wrapper", target = target)
        } else {
            templates[[length(templates) + 1]] =
                list(kind = sub("^template_", "", r), target = target)
        }
    }

    list(argv = argv[keep], import = imp, exports = exports,
         templates = templates, show = show, env = env, env_prefix = env_prefix)
}

# read a whole file, or standard input
read_target = function(target) {
    if(target %in% STDIN_TARGETS) {
        return(paste(readLines("stdin", warn = FALSE), collapse = "\n"))
    }
    if(!file.exists(target)) stop_wrap("File '", target, "' does not exist.")
    paste(readLines(target, warn = FALSE), collapse = "\n")
}

# write to a file, or standard output
write_target = function(txt, target) {
    if(target %in% STDOUT_TARGETS) {
        cat(txt, "\n", sep = "")
    } else {
        writeLines(txt, target)
    }
    invisible(txt)
}

# read the parameters from a JSON/YAML file
read_config = function(type, target) {
    content = read_target(target)
    cfg = if(type == "json") {
        if(!requireNamespace("jsonlite", quietly = TRUE)) {
            stop_wrap("Package 'jsonlite' is required for '@import_json'.")
        }
        jsonlite::fromJSON(content, simplifyVector = FALSE)
    } else {
        if(!requireNamespace("yaml", quietly = TRUE)) {
            stop_wrap("Package 'yaml' is required for '@import_yaml'.")
        }
        yaml::yaml.load(content)
    }
    if(!is.list(cfg) || is.null(names(cfg))) {
        stop_wrap("The imported file should contain a named list (an object).")
    }
    cfg
}

# the effective values of the arguments
effective_values = function(arguments) {
    vals = lapply(arguments, function(a) if(is.null(a$value)) a$default else a$value)
    names(vals) = names(arguments)
    vals[!names(vals) %in% DEFAULT_ARGUMENTS]
}

# write the effective parameters as JSON/YAML
write_export = function(arguments, type, target) {
    vals = effective_values(arguments)
    txt = if(type == "json") {
        if(!requireNamespace("jsonlite", quietly = TRUE)) {
            stop_wrap("Package 'jsonlite' is required for '@export_json'.")
        }
        as.character(jsonlite::toJSON(vals, auto_unbox = TRUE, pretty = TRUE,
            null = "null", digits = NA))
    } else {
        if(!requireNamespace("yaml", quietly = TRUE)) {
            stop_wrap("Package 'yaml' is required for '@export_yaml'.")
        }
        sub("\n$", "", as.character(yaml::as.yaml(vals)))
    }
    write_target(txt, target)
}

# name of the script, for generated templates
tool_name = function() {
    nm = argitect_options("__script_name__")
    if(is.null(nm)) nm = tryCatch(get_scriptname(), error = function(e) NULL)
    if(is.null(nm)) nm = "tool"
    basename(nm)
}

# JSON type of a mode
mode_json_type = function(mode) {
    switch(mode, i = "integer", f = "number", l = "boolean", "string")
}

# the validator metadata attached to an argument (enum values, ranges, ...)
arg_meta = function(a, type = NULL) {
    for(m in a$validate_info) {
        if(is.null(type) || identical(m$type, type)) return(m)
    }
    NULL
}

# ------------------------------------------------------------
# templates
# ------------------------------------------------------------

# one JSON Schema property for an argument
schema_property = function(a) {
    sv = a$spec_value
    p = list(description = a$desc)
    if(sv$arg_type == "$") {
        p$type = mode_json_type(sv$arg_mode)
    } else if(sv$arg_type == "@") {
        p$type = "array"
        p$items = list(type = mode_json_type(sv$arg_mode))
    } else if(sv$arg_type == "%") {
        p$type = "object"
    } else {
        p$type = "string"
    }
    en = arg_meta(a, "enum")
    if(!is.null(en)) {
        if(sv$arg_type == "$") p$enum = as.list(en$allowed)
        else if(sv$arg_type == "@") p$items$enum = as.list(en$allowed)
    }
    rg = arg_meta(a, "range")
    if(!is.null(rg) && sv$arg_type == "$") {
        p$minimum = rg$range[1]
        p$maximum = rg$range[2]
    }
    if(sv$arg_type == "@" && is.numeric(sv$arg_range) && length(sv$arg_range) == 2) {
        if(!is.na(sv$arg_range[1])) p$minItems = sv$arg_range[1]
        if(!is.na(sv$arg_range[2])) p$maxItems = sv$arg_range[2]
    }
    if(a$has_default && !is.null(a$default)) p$default = a$default
    p
}

template_json_schema = function(arguments) {
    props = list()
    required = character(0)
    for(a in arguments) {
        nm = a$arg_name[1]
        if(nm %in% DEFAULT_ARGUMENTS) next
        props[[nm]] = schema_property(a)
        if(a$is_mandatory) required = c(required, nm)
    }
    schema = list(`$schema` = "https://json-schema.org/draft/2020-12/schema",
                  title = tool_name(), type = "object",
                  additionalProperties = FALSE)
    if(length(required)) schema$required = as.list(unname(required))
    schema$properties = props
    as.character(jsonlite::toJSON(schema, auto_unbox = TRUE, pretty = TRUE, null = "null"))
}

# nf-core style nextflow_schema.json: "$defs" groups plus "allOf"
template_nf_core = function(arguments) {
    args = Filter(function(a) !a$arg_name[1] %in% DEFAULT_ARGUMENTS, arguments)
    is_io = function(a) !is.null(arg_meta(a, "file")) || !is.null(arg_meta(a, "dir"))
    io = Filter(is_io, args)
    other = Filter(function(a) !is_io(a), args)

    make_group = function(group_args, title, description) {
        props = list()
        for(a in group_args) {
            p = schema_property(a)
            if(!is.null(arg_meta(a, "file"))) p$format = "file-path"
            else if(!is.null(arg_meta(a, "dir"))) p$format = "directory-path"
            props[[a$arg_name[1]]] = p
        }
        list(title = title, type = "object", description = description,
             properties = props)
    }

    defs = list()
    if(length(io)) defs$input_output_options = make_group(io, "Input/output options",
        "Define where the pipeline should find input data and save output data.")
    if(length(other)) defs$other_parameters = make_group(other, "Other parameters",
        "Options for the analysis step.")

    req = Filter(function(a) a$is_mandatory, args)
    schema = list(`$schema` = "https://json-schema.org/draft/2020-12/schema",
                  `$id` = "https://example.com/nextflow_schema.json",
                  title = paste0(tool_name(), " pipeline parameters"),
                  description = paste0("Parameters generated by argitect from ",
                                       tool_name(), "."),
                  type = "object",
                  `$defs` = defs,
                  allOf = lapply(names(defs), function(g) list(`$ref` = paste0("#/$defs/", g))))
    if(length(req)) schema$required = as.list(unname(vapply(req, function(a) a$arg_name[1], "")))
    as.character(jsonlite::toJSON(schema, auto_unbox = TRUE, pretty = TRUE, null = "null"))
}

# a "<param>" for Galaxy from one argument
galaxy_param = function(a) {
    nm = a$arg_name[1]
    sv = a$spec_value
    label = gsub("\"", "&quot;", a$desc)

    if(sv$arg_type == "$" && sv$arg_mode == "l") {
        return(paste0('    <param name="', nm, '" type="boolean" truevalue="--',
            gsub("_", "-", nm), '" falsevalue="" checked="',
            if(isTRUE(a$default)) "true" else "false", '" label="', label, '"/>'))
    }
    # input file -> <param type="data">
    fm = arg_meta(a, "file")
    if(!is.null(fm) && sv$arg_type %in% c("$", "#", "@")) {
        fmt = "data"
        if(length(fm$extensions)) fmt = sub("^\\.", "", fm$extensions[1])
        return(paste0('    <param name="', nm, '" type="data" format="', fmt, '"',
            if(sv$arg_type == "@") ' multiple="true"' else "",
            ' label="', label, '"/>'))
    }
    en = arg_meta(a, "enum")
    if(!is.null(en)) {
        opts = paste0('      <option value="', en$allowed, '"',
            ifelse(!is.null(a$default) && !is.na(a$default) && en$allowed == a$default,
                   ' selected="true"', ""), ">", en$allowed, "</option>", collapse = "\n")
        return(paste0('    <param name="', nm, '" type="select" label="', label, '">\n',
            opts, '\n    </param>'))
    }
    if(sv$arg_mode == "i") {
        rg = arg_meta(a, "range")
        extra = ""
        if(!is.null(rg)) extra = paste0(' min="', rg$range[1], '" max="', rg$range[2], '"')
        if(!is.null(a$default)) extra = paste0(extra, ' value="', a$default, '"')
        return(paste0('    <param name="', nm, '" type="integer"', extra,
            ' label="', label, '"/>'))
    }
    if(sv$arg_mode == "f") {
        rg = arg_meta(a, "range")
        extra = ""
        if(!is.null(rg)) extra = paste0(' min="', rg$range[1], '" max="', rg$range[2], '"')
        if(!is.null(a$default)) extra = paste0(extra, ' value="', a$default, '"')
        return(paste0('    <param name="', nm, '" type="float"', extra,
            ' label="', label, '"/>'))
    }
    multi = if(sv$arg_type == "@") ' multiple="true"' else ""
    paste0('    <param name="', nm, '" type="text"', multi,
        if(isTRUE(sv$optional)) ' optional="true"' else "",
        ' label="', label, '"/>')
}

# the "$name" placeholder of an argument inside <command>
galaxy_command_arg = function(a) {
    nm = a$arg_name[1]
    sv = a$spec_value
    opt = paste0("--", gsub("_", "-", nm))
    if(sv$arg_type == "$" && sv$arg_mode == "l") return(paste0("$", nm))
    if(sv$arg_type == "@") {
        return(paste0("#for v in $", nm, "# ", opt, " '$v' #end for#"))
    }
    if(sv$arg_type == "%") return("")
    if(sv$arg_type == "#") return(paste0("'$", nm, "'"))
    paste0(opt, " '$", nm, "'")
}

template_galaxy = function(arguments) {
    tool = sub("\\..*$", "", tool_name())
    tool = gsub("[^A-Za-z0-9_]", "_", tool)
    args = Filter(function(a) !a$arg_name[1] %in% DEFAULT_ARGUMENTS, arguments)

    inputs = paste(vapply(args, galaxy_param, ""), collapse = "\n")
    cmd = paste(vapply(args, galaxy_command_arg, ""), collapse = " \\\n      ")

    paste0('<?xml version="1.0"?>\n',
        '<!-- generated by argitect from ', tool_name(), ' -->\n',
        '<tool id="', tool, '" name="', tool, '" version="0.1.0" profile="22.05">\n',
        '  <description>', gsub("\"", "&quot;", tool), '</description>\n',
        '  <command detect_errors="exit_code"><![CDATA[\n',
        '    Rscript \'$__tool_directory__/', tool_name(), '\' \\\n      ',
        cmd, '\n  ]]></command>\n',
        '  <inputs>\n', inputs, '\n  </inputs>\n',
        '  <!-- TODO: declare <outputs> and <tests> -->\n',
        '</tool>\n')
}

# render a default value as a Python literal
py_literal = function(x) {
    if(is.null(x)) return("None")
    if(is.logical(x) && length(x) == 1) return(if(isTRUE(x)) "True" else "False")
    if(is.character(x) && length(x) == 1) return(deparse(x))
    if(is.numeric(x) && length(x) == 1) return(as.character(x))
    if(length(x) == 0) return("[]")
    paste0("[", paste(vapply(as.list(x), py_literal, ""), collapse = ", "), "]")
}

# one "name = value" entry for the Snakemake/Nextflow params block
template_param_line = function(a, indent = "        ") {
    nm = a$arg_name[1]
    sv = a$spec_value
    d = py_literal(a$default)
    if(sv$arg_type == "@") {
        return(paste0(indent, nm, " = \" \".join([\"--", gsub("_", "-", nm),
            " '%s'\" % v for v in config.get(\"", nm, "\", [])]),"))
    }
    if(sv$arg_type == "$" && sv$arg_mode == "l") {
        return(paste0(indent, nm, " = \"--", gsub("_", "-", nm),
            "\" if config.get(\"", nm, "\", ", d, ") else \"\","))
    }
    paste0(indent, nm, " = config.get(\"", nm, "\", ", d, "),")
}

template_snakemake = function(arguments) {
    args = Filter(function(a) !a$arg_name[1] %in% DEFAULT_ARGUMENTS, arguments)
    params = paste(vapply(args, template_param_line, ""), collapse = "\n")
    calls = paste(vapply(args, function(a) {
        nm = a$arg_name[1]
        sv = a$spec_value
        opt = paste0("--", gsub("_", "-", nm))
        if(sv$arg_type == "$" && sv$arg_mode == "l") return(paste0("{params.", nm, "}"))
        if(sv$arg_type == "@") return(paste0("{params.", nm, "}"))
        paste0(opt, " {params.", nm, "}")
    }, ""), collapse = " ")

    paste0("# generated by argitect from ", tool_name(), "\n",
        "# TODO: fill in the input/output sections\n",
        "rule ", sub("\\..*$", "", tool_name()), ":\n",
        "    input:\n",
        "    output:\n",
        "    params:\n", params, "\n",
        "    threads: config.get(\"threads\", 1),\n",
        "    shell:\n",
        "        \"Rscript scripts/", tool_name(), " ", calls, "\"\n")
}

template_nextflow = function(arguments) {
    args = Filter(function(a) !a$arg_name[1] %in% DEFAULT_ARGUMENTS, arguments)
    defs = paste(Filter(nzchar, vapply(args, function(a) {
        if(a$spec_value$arg_type != "@") return("")
        nm = a$arg_name[1]
        paste0("    def ", nm, "Args = (params.", nm, " ?: []).collect { \"--",
               gsub("_", "-", nm), " ${it}\" }.join(\" \")\n")
    }, "")), collapse = "")
    calls = paste(vapply(args, function(a) {
        nm = a$arg_name[1]
        sv = a$spec_value
        opt = paste0("--", gsub("_", "-", nm))
        if(sv$arg_type == "$" && sv$arg_mode == "l") {
            return(paste0("${params.", nm, " != null && params.", nm,
                          " ? \"--", gsub("_", "-", nm), "\" : \"\"}"))
        }
        if(sv$arg_type == "@") return(paste0("${", nm, "Args}"))
        paste0(opt, " ${params.", nm, "}")
    }, ""), collapse = " \\\n        ")
    decl = paste(vapply(args, function(a) {
        nm = a$arg_name[1]
        d = if(is.null(a$default)) "null" else if(is.logical(a$default)) tolower(as.character(a$default)) else deparse(a$default)[1]
        paste0("    ", nm, " = ", d)
    }, ""), collapse = "\n")

    paste0("// generated by argitect from ", tool_name(), "\n",
        "// TODO: fill in the input/output sections\n",
        "process ", toupper(sub("\\..*$", "", tool_name())), " {\n",
        "    input:\n",
        "    output:\n",
        "    script:\n",
        defs,
        "    \"\"\"\n",
        "    Rscript ${projectDir}/bin/", tool_name(), " \\\n        ",
        calls, "\n    \"\"\"\n",
        "}\n\n",
        "params {\n", decl, "\n}\n")
}

# absolute path of the running script (for generated wrappers)
script_path = function() {
    nm = argitect_options("__script_name__")
    if(is.null(nm)) nm = tryCatch(get_scriptname(), error = function(e) NULL)
    if(is.null(nm)) return("script.R")
    normalizePath(nm, mustWork = FALSE)
}

# a shell wrapper that calls the script with all its arguments
template_wrapper = function(arguments) {
    script = script_path()
    if(.Platform$OS.type == "windows") {
        paste0("@echo off\r\n",
               "rem generated by argitect\r\n",
               "Rscript \"", script, "\" %*\r\n")
    } else {
        paste0("#!/usr/bin/env bash\n",
               "# generated by argitect\n",
               "exec Rscript \"", script, "\" \"$@\"\n")
    }
}

# a Common Workflow Language CommandLineTool
template_cwl = function(arguments) {
    tool = sub("\\..*$", "", tool_name())
    args = Filter(function(a) !a$arg_name[1] %in% DEFAULT_ARGUMENTS, arguments)

    inputs = character(0)
    for(a in args) {
        nm = a$arg_name[1]
        sv = a$spec_value
        type = if(sv$arg_type == "$" && sv$arg_mode == "l") "boolean"
               else if(sv$arg_type == "$" && (sv$arg_mode == "i" || isTRUE(sv$counting))) "int"
               else if(sv$arg_type == "$" && sv$arg_mode == "f") "double"
               else "string"
        if(!is.null(arg_meta(a, "file"))) type = "File"
        if(sv$arg_type == "@") type = paste0(type, "[]")

        inputs = c(inputs, paste0("  ", nm, ":"),
            paste0("    type: ", type))
        if(a$has_default && !is.null(a$default) && length(a$default) == 1) {
            d = a$default
            if(is.logical(d)) d = if(isTRUE(d)) "true" else "false"
            else if(is.character(d)) d = paste0("\"", d, "\"")
            inputs = c(inputs, paste0("    default: ", as.character(d)))
        }
        if(sv$arg_type != "#") {
            inputs = c(inputs, "    inputBinding:", paste0("      prefix: --", gsub("_", "-", nm)))
        } else {
            inputs = c(inputs, "    inputBinding:", "      position: 1")
        }
        if(!is.null(arg_meta(a, "enum"))) {
            inputs = c(inputs, paste0("    doc: \"one of: ",
                paste(arg_meta(a, "enum")$allowed, collapse = ", "), "\""))
        }
    }

    paste0("#!/usr/bin/env cwl-runner\n",
        "cwlVersion: v1.2\n",
        "class: CommandLineTool\n",
        "label: ", tool, "\n",
        "doc: \"generated by argitect from ", tool_name(), "\"\n",
        "baseCommand: [Rscript, ", tool_name(), "]\n",
        "inputs:\n", paste(inputs, collapse = "\n"), "\n",
        "# TODO: declare outputs (CWL requires at least one)\n",
        "outputs: {}\n")
}

# generate one template as a string
template_output = function(arguments, kind) {
    switch(kind,
        json_schema = template_json_schema(arguments),
        nf_core = template_nf_core(arguments),
        cwl = template_cwl(arguments),
        wrapper = template_wrapper(arguments),
        galaxy = template_galaxy(arguments),
        snakemake = template_snakemake(arguments),
        nextflow = template_nextflow(arguments),
        stop_wrap("Unknown template kind '", kind, "'."))
}
