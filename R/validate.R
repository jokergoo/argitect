
# ============================================================
# User-supplied validators for parsed values
# ============================================================
#
# `argitect(validate = list(genome = validate_enum(c("hg19", "hg38"))))`
# Each element is a function called as f(name, value) or f(name, value, values):
#   name    the argument name
#   value   the value of that argument (parsed value, or its default)
#   values  (optional) a named list of the values of all arguments
# Simple validators only need (name, value); cross-argument ones add a third
# parameter. A validator returns NULL, TRUE or a length-zero vector when the
# value is acceptable; anything else is used as the error message.
#
# Validators only look at the values that were finally obtained (from the
# command line or from defaults); they never need to know where a value came
# from. "Presence" for validate_pair()/validate_exclude() is therefore also
# judged from the effective values, see is_set().

# "min_count" -> "--min-count"
flag_name = function(name) paste0("--", gsub("_", "-", name))

# a human-readable rendering of any parsed value: scalar, vector, named
# vector, hash (list) or nested list
format_value = function(x) {
    if(is.null(x)) return("NULL")
    if(is.list(x)) {
        nms = names(x)
        parts = vapply(seq_along(x), function(i) {
            v = format_value(x[[i]])
            if(!is.null(nms) && nzchar(nms[i])) paste0(nms[i], "=", v) else v
        }, character(1))
        return(paste(parts, collapse = ", "))
    }
    if(length(x) == 0) return(paste0(class(x)[1], "(0)"))
    if(length(x) == 1) return(as.character(x))
    nms = names(x)
    if(!is.null(nms) && any(nzchar(nms))) {
        return(paste(paste0(nms, "=", as.character(x)), collapse = ", "))
    }
    paste(as.character(x), collapse = ", ")
}

# is an argument effectively "set"? a logical is set when it is TRUE, any
# other value when it is not NULL
is_set = function(x) {
    if(is.null(x)) return(FALSE)
    if(is.logical(x) && length(x) == 1) return(isTRUE(x))
    TRUE
}

# whether an argument was explicitly given (on the command line, in the
# environment, or in a configuration file); a value that only comes from a
# default does not count as given
is_given = function(values, nm) {
    if(is.null(values)) return(FALSE)
    if(!nm %in% attr(values, "given")) return(FALSE)
    is_set(values[[nm]])
}

# call a validator with two or three arguments, depending on how many it declares
call_validator = function(f, name, value, values) {
    fm = formals(f)
    if(length(fm) >= 3 || "values" %in% names(fm)) {
        f(name, value, values)
    } else {
        f(name, value)
    }
}

# run the validators after parsing/validation, before exporting the values
run_validators = function(validators, arguments) {
    if(length(validators) == 0) return(invisible(NULL))
    if(!is.list(validators)) {
        stop_wrap("`validate` should be a list of validator functions, e.g. ",
                  "list(genome = validate_enum(c(\"hg19\", \"hg38\"))).")
    }

    all = lapply(arguments, function(a) if(is.null(a$value)) a$default else a$value)
    names(all) = names(arguments)
    # which arguments were explicitly given (instead of taking a default)
    attr(all, "given") = names(all)[vapply(arguments, function(a) isTRUE(a$given), logical(1))]

    nms = names(validators)
    if(is.null(nms)) nms = rep("", length(validators))
    for(i in seq_along(validators)) {
        nm = nms[i]
        f = validators[[i]]
        if(!is.function(f)) {
            stop_wrap("`validate` should contain functions (use validate_*()).")
        }
        # an unnamed entry (or one named "") is a cross-argument check that is
        # not tied to a single option, e.g. validate_one_of()
        global = !nzchar(nm)
        if(!global && !nm %in% names(arguments)) {
            stop_wrap("`validate` refers to '", nm, "', which is not an argument.")
        }
        msg = if(global) call_validator(f, "", NULL, all) else call_validator(f, nm, all[[nm]], all)
        if(is.null(msg) || isTRUE(msg) || length(msg) == 0) next
        stop_wrap(paste(as.character(msg), collapse = " "))
    }
    invisible(NULL)
}

#' Validators for parsed argument values
#'
#' @description
#' `argitect(validate = ...)` takes a named list of validator functions, one
#' for each argument, that are called after parsing and after the built-in
#' checks (mandatory arguments, ranges, defaults). They are meant for checks
#' that depend on the meaning of a value (is it an allowed genome build? does
#' the file exist? are two options mutually exclusive?) rather than on its
#' type.
#'
#' Several validators can be combined for one argument with
#' `validate_compose()`: they are checked in the order given, and the first
#' failure is reported, e.g.
#' `list(input = validate_compose(validate_file(extensions = ".bam"), validate_exclude("sam")))`.
#'
#' An entry named after an argument is called with that argument's value. An
#' entry without a name (or with the name `""`) is a cross-argument check that
#' is not tied to a single option: `validate_one_of()`, `validate_exclude()` and
#' the other validators that look at several options belong there, e.g.
#' `list(validate_one_of(c("vcf", "bam")))`.
#'
#' A validator that only looks at its own argument has the signature
#' `function(name, value)`, where `name` is the argument name and `value` is
#' the value of that argument (the parsed value, or its default). A
#' cross-argument validator adds a third parameter, `values`, a named list of
#' the values of all arguments. `values` holds the effective values (a
#' default is used when an argument was not given), and it carries a `"given"`
#' attribute with the names of the arguments that were given explicitly on the
#' command line, in the environment, or in a configuration file.
#' `validate_exclude()` decides presence from that attribute, so that a value
#' that only comes from a default does not count: `--foo a` is fine when `bar`
#' has a default and `--foo` and `--bar` exclude each other, and only an
#' explicitly given `--bar` conflicts.
#'
#' The other validators use the effective value instead. A variable in the
#' calling environment gives the argument a default: a concrete value (a
#' scalar, a vector or a list) counts as present, while a variable that is
#' `NULL` makes the argument truly optional and counts as absent, exactly like
#' a trailing `?`. So `--bar b` satisfies `validate_pair("foo")` when `foo` has
#' a concrete default, but not when `foo` is `NULL`.
#'
#' A validator returns `NULL`, `TRUE` or a length-zero vector when the value
#' is acceptable. Any other return value is used as the error message, so a
#' validator has complete freedom over the wording. The `validate_*()`
#' functions below create such validators.
#'
#' @param all Allowed values.
#' @param range Numeric range, `c(lower, upper)`.
#' @param pattern A regular expression the value should match.
#' @param must_exist Whether the file/directory must already exist.
#' @param extensions Allowed file extensions, e.g. `c(".bam", ".cram")`.
#' @param readable Whether the file must be readable.
#' @param create Whether to create the directory when it is missing.
#' @param other The name of the other argument (for `validate_pair()`,
#'   `validate_exclude()`, `validate_dependencies()`, `validate_le()` and
#'   `validate_ge()`).
#' @param names The argument names for `validate_one_of()`.
#' @param required,types For `validate_table()`: the columns that must be
#'   present, and a named character vector of the expected column types
#'   (`"character"`, `"numeric"`, `"integer"` or `"logical"`).
#' @param header,check.names,nrows Arguments of `validate_table()` that are
#'   passed to [read.table()], with the defaults `header = TRUE`,
#'   `check.names = FALSE` and `nrows = 1000`, so that only the head of a large
#'   table is read.
#' @param ... For `validate_table()`, further arguments passed to [read.table()].
#'   For `validate_compose()`, two or more validators (as returned by the other
#'   `validate_*()` functions, or functions of `(name, value)`).
#' @param nlines For `validate_bed()`: the number of records that are checked.
#'   A BED file can be very large, so only the head of the file is inspected;
#'   the detailed check belongs in the script.
#' @param min_cols,max_cols For `validate_bed()`: the allowed number of
#'   columns of a BED record.
#' @param check_strand Whether `validate_bed()` checks the strand column (which
#'   should be `+`, `-`, `.` or `*`).
#' @param sep For `validate_genomic_regions()`, the separator between multiple
#'   regions. For `validate_table()`, the column separator passed to
#'   [read.table()] (default `"\t"`).

#'
#' @return A function to be used in the `validate` list of [`argitect()`].
#'
#' @details
#' `validate_enum()` checks that all values are in `all`;
#' `validate_range()` checks that they lie inside `range`;
#' `validate_pattern()` checks a regular expression; `validate_file()` and
#' `validate_dir()` check paths (existence, readability, extension) and can
#' create the directory; `validate_pair()` requires two options to be given
#' together; `validate_exclude()` forbids giving them together;
#' `validate_dependencies()` requires `other` to be given whenever this one
#' is (but not the other way around); `validate_le()` and `validate_ge()`
#' compare this value with another argument; `validate_one_of()` requires at
#' least one of the named arguments to be set;
#' `validate_genomic_regions()` checks that the value looks like a genomic
#' region (`"chr1"`, `"chr1:1000"`, `"chr1:1000-2000"`, `"chr1:1000-"`,
#' `"chr1:-2000"`), without changing its storage (it stays a character).
#' `validate_table()` checks that a table has the required columns with the
#' expected types (it reads the table with [read.table()], the arguments of
#' which can be given, e.g. `quote` or `comment.char`), and `validate_bed()`
#' checks the first records of a BED file
#' (at least three columns, numeric coordinates in order, and a valid strand).
#'
#' @examples
#' e = new.env()
#' argitect(
#'     "genome=s", "Reference genome.",
#'     "input=s", "Input file.",
#'     envir = e, argv_str = "--genome hg19 --input data.txt",
#'     validate = list(
#'         genome = validate_enum(c("hg19", "hg38")),
#'         input = validate_file(must_exist = FALSE)
#'     )
#' )
#'
#' # a hand-written validator returns a message, or NULL
#' e = new.env()
#' try(argitect("size=i", "Size.", envir = e, argv_str = "--size 100",
#'     validate = list(size = function(name, value) {
#'         if(value > 10) paste0("--", name, " must be <= 10 (got ", value, ").")
#'     })))
#'
#' @name validate
NULL

#' @rdname validate
#' @export
validate_enum = function(all) {
    force(all)
    f = function(name, value) {
        if(is.null(value)) return(NULL)
        bad = !(value %in% all)
        if(!any(bad)) return(NULL)
        m = paste0("Option '", flag_name(name), "' should be one of: ",
               paste(all, collapse = ", "),
               " (got '", format_value(value[bad]), "').")
        # suggest a close match for a single wrong value; a transposition
        # (same characters, e.g. "hg83" vs "hg38") counts as very close
        if(length(value) == 1 && length(all)) {
            d = utils::adist(value, all)
            key = function(x) paste(sort(strsplit(x, "")[[1]]), collapse = "")
            same = vapply(all, function(x) identical(key(x), key(value)), logical(1))
            d[same] = 0
            k = which.min(d)
            if(d[k] <= max(1, nchar(value) %/% 2)) {
                m = paste0(m, " Did you mean '", all[k], "'?")
            }
        }
        m
    }
    attr(f, "argitect") = list(type = "enum", allowed = all)
    f
}

#' @rdname validate
#' @export
validate_range = function(range) {
    force(range)
    if(!is.numeric(range) || length(range) != 2) {
        stop_wrap("`range` should be a numeric vector of length 2.")
    }
    f = function(name, value) {
        if(is.null(value)) return(NULL)
        bad = is.na(value) | value < range[1] | value > range[2]
        if(!any(bad)) return(NULL)
        paste0("Option '", flag_name(name), "' should be between ",
               range[1], " and ", range[2],
               " (got ", format_value(value[bad]), ").")
    }
    attr(f, "argitect") = list(type = "range", range = range)
    f
}

#' @rdname validate
#' @export
validate_pattern = function(pattern) {
    force(pattern)
    function(name, value) {
        if(is.null(value)) return(NULL)
        bad = !grepl(pattern, value)
        if(!any(bad)) return(NULL)
        paste0("Option '", flag_name(name), "' should match '",
               pattern, "' (got '", format_value(value[which(bad)[1]]), "').")
    }
}

#' @rdname validate
#' @export
validate_file = function(must_exist = TRUE, extensions = NULL, readable = TRUE) {
    force(must_exist); force(extensions); force(readable)
    f = function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(!is.null(extensions) && !any(endsWith(tolower(f), tolower(extensions)))) {
                return(paste0("Option '", flag_name(name),
                    "' should be a file with extension ",
                    paste(extensions, collapse = ", "), " (got '", f, "')."))
            }
            if(must_exist && !file.exists(f)) {
                return(paste0("File '", f, "' given to option '",
                    flag_name(name), "' does not exist."))
            }
            if(readable && file.exists(f) && file.access(f, 4) != 0) {
                return(paste0("File '", f, "' given to option '",
                    flag_name(name), "' is not readable."))
            }
        }
        NULL
    }
    attr(f, "argitect") = list(type = "file", extensions = extensions)
    f
}

#' @rdname validate
#' @export
validate_dir = function(must_exist = TRUE, create = FALSE) {
    force(must_exist); force(create)
    f = function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(!dir.exists(f) && create) dir.create(f, recursive = TRUE, showWarnings = FALSE)
            if(!dir.exists(f)) {
                return(paste0("Directory '", f, "' given to option '",
                    flag_name(name), "' does not exist."))
            }
        }
        NULL
    }
    attr(f, "argitect") = list(type = "dir")
    f
}

#' @rdname validate
#' @export
validate_pair = function(other) {
    force(other)
    function(name, value, values) {
        # a concrete default (a scalar, a vector or a list) counts as present,
        # while a NULL default (a variable that exists but has no value) does not
        a = is_set(value)
        b = is_set(values[[other]])
        if(a == b) return(NULL)
        if(a) {
            paste0("Option '", flag_name(name), "' requires option '",
                   flag_name(other), "'.")
        } else {
            paste0("Option '", flag_name(other), "' requires option '",
                   flag_name(name), "'.")
        }
    }
}

#' @rdname validate
#' @export
validate_exclude = function(other) {
    force(other)
    f = function(name, value, values) {
        if(!(is_given(values, name) && is_given(values, other))) return(NULL)
        paste0("Options '", flag_name(name), "' and '", flag_name(other),
               "' cannot be used together.")
    }
    attr(f, "constraint") = list(type = "exclude", other = other)
    f
}


#' @rdname validate
#' @export
validate_genomic_regions = function(sep = ",") {
    force(sep)
    function(name, value) {
        if(is.null(value)) return(NULL)
        bad = character(0)
        for(v in value) {
            rs = trimws(strsplit(as.character(v), sep, fixed = TRUE)[[1]])
            for(r in rs) {
                if(!is_valid_region(r)) bad = c(bad, r)
            }
        }
        if(length(bad)) {
            return(paste0("Option '", flag_name(name),
                "' should be genomic regions like 'chr1:1-100' (invalid: '",
                paste(bad, collapse = "', '"), "')."))
        }
        NULL
    }
}

# "chr1", "1", "chr1:1000", "chr1:1000-2000", "chr1:1000-", "chr1:-2000"
is_valid_region = function(r) {
    if(!nzchar(r)) return(FALSE)
    pos = regexpr(":", r, fixed = TRUE)[1]
    if(pos < 0) return(grepl("^[A-Za-z0-9_.]+$", r))
    chr = substr(r, 1, pos - 1)
    if(!grepl("^[A-Za-z0-9_.]+$", chr)) return(FALSE)
    coord = substr(r, pos + 1, nchar(r))
    # "1000", "1000-2000", "1000-", "-2000"
    if(!grepl("^[0-9]+(-[0-9]+)?$|^[0-9]+-$|^-[0-9]+$", coord)) return(FALSE)
    parts = strsplit(coord, "-", fixed = TRUE)[[1]]
    if(length(parts) == 2 && nzchar(parts[1]) && nzchar(parts[2])) {
        return(as.numeric(parts[1]) <= as.numeric(parts[2]))
    }
    TRUE
}


#' @rdname validate
#' @export
validate_dependencies = function(other) {
    force(other)
    function(name, value, values) {
        if(!is_set(value)) return(NULL)
        missing = other[!vapply(other, function(o) is_set(values[[o]]), logical(1))]
        if(!length(missing)) return(NULL)
        paste0("Option '", flag_name(name), "' requires ",
               paste(flag_name(missing), collapse = ", "), ".")
    }
}

#' @rdname validate
#' @export
validate_le = function(other) {
    force(other)
    function(name, value, values) {
        if(is.null(value) || is.null(values[[other]])) return(NULL)
        if(all(value <= values[[other]])) return(NULL)
        paste0("Option '", flag_name(name), "' should be <= '", flag_name(other),
               "' (got ", format_value(value), " > ", format_value(values[[other]]), ").")
    }
}

#' @rdname validate
#' @export
validate_ge = function(other) {
    force(other)
    function(name, value, values) {
        if(is.null(value) || is.null(values[[other]])) return(NULL)
        if(all(value >= values[[other]])) return(NULL)
        paste0("Option '", flag_name(name), "' should be >= '", flag_name(other),
               "' (got ", format_value(value), " < ", format_value(values[[other]]), ").")
    }
}

#' @rdname validate
#' @export
validate_one_of = function(names) {
    force(names)
    function(name, value, values) {
        if(any(vapply(names, function(n) is_set(values[[n]]), logical(1)))) return(NULL)
        paste0("At least one of ", paste(flag_name(names), collapse = ", "),
               " should be given.")
    }
}


#' @rdname validate
#' @export
validate_compose = function(...) {
    fs = list(...)
    for(f in fs) {
        if(!is.function(f)) {
            stop_wrap("`validate_compose()` takes validator functions, e.g. ",
                      "validate_compose(validate_enum(c(\"a\", \"b\")), validate_file()).")
        }
    }
    force(fs)
    f = function(name, value, values) {
        for(g in fs) {
            msg = call_validator(g, name, value, values)
            if(!is.null(msg) && !isTRUE(msg) && length(msg) > 0) return(msg)
        }
        NULL
    }
    # keep the help metadata (enum values, ranges, file types) of every part
    info = list()
    con = NULL
    for(g in fs) {
        i = attr(g, "argitect")
        if(!is.null(i)) info = c(info, list(i))
        if(is.null(con)) con = attr(g, "constraint")
    }
    if(length(info)) attr(f, "argitect") = info
    if(!is.null(con)) attr(f, "constraint") = con
    f
}

#' @rdname validate
#' @export
validate_table = function(required = NULL, types = NULL, header = TRUE, sep = "\t",
                          check.names = FALSE, nrows = 1000L, ...) {
    force(required); force(types); force(header); force(sep)
    force(check.names); force(nrows)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(!file.exists(f)) {
                return(paste0("File '", f, "' given to option '",
                    flag_name(name), "' does not exist."))
            }
            tb = tryCatch(utils::read.table(f, header = header, sep = sep,
                                            check.names = check.names,
                                            nrows = nrows, ...),
                          error = function(e) NULL)
            if(is.null(tb) || !ncol(tb)) {
                return(paste0("File '", f, "' given to option '",
                    flag_name(name), "' is not a table with a header."))
            }
            missing = setdiff(required, colnames(tb))
            if(length(missing)) {
                return(paste0("File '", f, "' is missing column",
                    if(length(missing) > 1) "s" else "", ": ",
                    paste0("'", missing, "'", collapse = ", "), "."))
            }
            if(length(types)) {
                for(k in names(types)) {
                    if(!k %in% colnames(tb)) next
                    want = types[[k]]
                    col = tb[[k]]
                    ok = switch(want,
                        character = is.character(col) || is.factor(col),
                        numeric = is.numeric(col),
                        integer = is.numeric(col),
                        logical = is.logical(col),
                        TRUE)
                    if(!ok) {
                        return(paste0("Column '", k, "' in '", f,
                            "' should be ", want, "."))
                    }
                }
            }
        }
        NULL
    }
}

#' @rdname validate
#' @export
validate_bed = function(nlines = 1000L, min_cols = 3L, max_cols = Inf, check_strand = TRUE) {
    force(nlines); force(min_cols); force(max_cols); force(check_strand)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(!file.exists(f)) {
                return(paste0("File '", f, "' given to option '",
                    flag_name(name), "' does not exist."))
            }
            # only the first `nlines` records are inspected: a BED file can be
            # very large, and the detailed check belongs to the script
            records = read_bed_head(f, nlines)
            if(!length(records)) {
                return(paste0("File '", f, "' contains no BED record."))
            }
            for(i in seq_along(records)) {
                flds = strsplit(records[i], "\t", fixed = TRUE)[[1]]
                if(length(flds) < min_cols) {
                    return(paste0("Line ", i, " of '", f, "' has ", length(flds),
                        " column", if(length(flds) > 1) "s" else "",
                        "; a BED record needs at least ", min_cols, "."))
                }
                if(length(flds) > max_cols) {
                    return(paste0("Line ", i, " of '", f, "' has ", length(flds),
                        " columns; at most ", max_cols, " are allowed."))
                }
                if(!nzchar(flds[1])) {
                    return(paste0("Line ", i, " of '", f, "': the chromosome name is empty."))
                }
                st = suppressWarnings(as.numeric(flds[2]))
                en = suppressWarnings(as.numeric(flds[3]))
                if(is.na(st) || is.na(en)) {
                    return(paste0("Line ", i, " of '", f,
                        "': the start and end should be numeric."))
                }
                if(st > en) {
                    return(paste0("Line ", i, " of '", f, "': start (", st,
                        ") is greater than end (", en, ")."))
                }
                if(check_strand && length(flds) >= 6 && nzchar(flds[6]) &&
                   !flds[6] %in% c("+", "-", ".", "*")) {
                    return(paste0("Line ", i, " of '", f,
                        "': the strand should be '+', '-', '.' or '*' (got '",
                        flds[6], "')."))
                }
            }
        }
        NULL
    }
}

# the first `nlines` records of a BED file (blank lines, track/browser lines
# and comments are skipped)
read_bed_head = function(file, nlines) {
    con = base::file(file, open = "r")
    on.exit(close(con), add = TRUE)
    records = character(0)
    while(length(records) < nlines) {
        lns = readLines(con, n = max(nlines, 1000L), warn = FALSE)
        if(!length(lns)) break
        lns = lns[nzchar(lns)]
        lns = lns[!startsWith(lns, "#") & !startsWith(lns, "track") &
                  !startsWith(lns, "browser")]
        records = c(records, lns)
    }
    utils::head(records, nlines)
}
