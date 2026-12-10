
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
# from. "Presence" for validate_group()/validate_exclude() is therefore also
# judged from the effective values, see is_set().

# "min_count" -> "--min-count"
# map a name or an alias to the first name of its argument; NULL when unknown
canonical_name = function(nm, arguments) {
    for(a in arguments) {
        if(nm %in% a$arg_name) return(a$arg_name[1])
    }
    NULL
}

# the alias -> first name map of all arguments, carried by `values`
name_map = function(arguments) {
    m = character(0)
    for(a in arguments) {
        for(n in a$arg_name) m[n] = a$arg_name[1]
    }
    m
}

# resolve names or aliases against the map carried by `values`
ov_name = function(values, nm) {
    m = attr(values, "canonical")
    if(is.null(m) || !is.character(nm)) return(nm)
    hit = m[nm]
    ok = !is.na(hit)
    nm[ok] = unname(hit[ok])
    nm
}

resolve_names = function(nm, values) ov_name(values, nm)

# the values of all arguments as they are passed to a validator, a transform or
# a computed default: a list named after the first name of each argument, in
# which any of the names (aliases included) can be used with [[, [ or $
new_option_values = function(x, arguments) {
    attr(x, "given") = names(x)[vapply(arguments, function(a) isTRUE(a$given), logical(1))]
    attr(x, "canonical") = name_map(arguments)
    class(x) = c("option_values", "list")
    x
}

#' @export
`[[.option_values` = function(x, i, ...) {
    unclass(x)[[ov_name(x, i)]]
}

#' @export
`$.option_values` = function(x, name) {
    unclass(x)[[ov_name(x, name)]]
}

#' @export
`[.option_values` = function(x, i, ...) {
    cls = class(x)
    a = attributes(x)
    out = unclass(x)[ov_name(x, i)]
    attr(out, "given") = a$given
    attr(out, "canonical") = a$canonical
    class(out) = cls
    out
}

#' @export
print.option_values = function(x, ...) {
    y = unclass(x)
    attr(y, "given") = NULL
    attr(y, "canonical") = NULL
    attr(y, "class") = NULL
    print(y, ...)
    invisible(x)
}

# "arg" -> "--arg", and the name of a hash key "arg$a" -> "--arg a"
flag_name = function(name) paste0("--", gsub("_", "-", gsub("$", " ", name, fixed = TRUE)))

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

# whether an argument was explicitly given (on the command line, in the system
# environment variables via "@env", or in a configuration file); a value that
# only comes from a default does not count as given
is_given = function(values, nm) {
    if(is.null(values)) return(FALSE)
    nm = ov_name(values, nm)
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
    # the class makes `values[["alias"]]` work as well
    all = new_option_values(all, arguments)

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
        # the name may be any of the argument's names, since aliases are unique
        if(!global) {
            cn = canonical_name(nm, arguments)
            if(!is.null(cn)) nm = cn
        }

        # a name of the form "arg$key" applies the validator to one key of a
        # hash, like the "arg$key" specifications that describe the keys
        parent = NULL
        key = NULL
        if(!global && grepl("$", nm, fixed = TRUE)) {
            pos = regexpr("$", nm, fixed = TRUE)[1]
            parent = substr(nm, 1, pos - 1)
            key = substr(nm, pos + 1, nchar(nm))
        }

        value = NULL
        if(!is.null(parent)) {
            # the parent may be referred to by an alias as well
            cn = canonical_name(parent, arguments)
            if(!is.null(cn)) parent = cn
            if(!parent %in% names(arguments)) {
                stop_wrap("`validate` refers to '", parent, "', which is not an argument.")
            }
            if(!identical(arguments[[parent]]$spec_value$arg_type, "%")) {
                stop_wrap("`validate` refers to '", nm, "', but '", parent,
                          "' is not a hash.")
            }
            subs = arguments[[parent]]$spec_value$arg_sub
            if(length(subs)) {
                keys = unlist(lapply(subs, function(s) s$arg_name))
                if(!key %in% keys) {
                    stop_wrap("`validate` refers to '", nm, "', which is not a ",
                              "sub-argument of '", parent, "'.", suggest_sub(key, subs))
                }
            }
            h = all[[parent]]
            if(is.list(h)) value = h[[key]]
            # report the canonical name, e.g. '--arg x' rather than '--a x'
            nm = paste0(parent, "$", key)
        } else if(!global && !nm %in% names(arguments)) {
            stop_wrap("`validate` refers to '", nm, "', which is not an argument.")
        }

        msg = if(global) {
            call_validator(f, "", NULL, all)
        } else if(!is.null(parent)) {
            call_validator(f, nm, value, all)
        } else {
            call_validator(f, nm, all[[nm]], all)
        }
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
#' @param all Allowed values.
#' @param range Numeric range, `c(lower, upper)`.
#' @param pattern A regular expression the value should match.
#' @param must_exist Whether the file/directory must already exist.
#' @param gzip For `validate_fasta()` and `validate_fastq()`, whether the file
#'   has to be gzip-compressed (`TRUE`), uncompressed (`FALSE`), or either
#'   (`NULL`, the default). The compression is detected from the magic bytes,
#'   not from the file name.
#' @param min_len For `validate_fasta()`, the minimum length of the (first)
#'   sequence.
#' @param nlines For `validate_fasta()`, `validate_vcf()` and `validate_gff()`,
#'   how many lines are inspected (default 1000).
#' @param n_records For `validate_fastq()`, how many records are inspected
#'   (default 100).
#' @param index For `validate_vcf()` and `validate_bam()`, whether a sibling
#'   index (`.tbi`/`.csi`, or `.bai`/`.csi`) must exist.
#' @param bgzf For `validate_gzip()`, whether the file has to be
#'   BGZF-compressed (the block-gzip format of BAM and bgzip'ed VCF) rather than
#'   plain gzip.
#' @param extensions Allowed file extensions, e.g. `c(".bam", ".cram")`.
#' @param readable Whether the file must be readable.
#' @param create Whether to create the directory when it is missing.
#' @param other The name of the other argument (for `validate_exclude()`,
#'   `validate_dependencies()`, `validate_le()` and `validate_ge()`).
#' @param names The argument names for `validate_group()` (the option the
#'   validator is attached to may be included, e.g.
#'   `a = validate_group(c("a", "b", "c"))`) and for `validate_one_of()`.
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
#' ## Names and aliases
#'
#' The names in the `validate` list may be any of the names of an argument, not
#' only the first one: `validate = list(size = ...)` and
#' `validate = list(length = ...)` are the same for
#' `"length|size=i"`. The same holds for the `other` argument of the
#' cross-argument validators, for the `"arg$key"` form, and for the names in the
#' `transform` and `default` lists of [`argitect()`].
#'
#' The `values` argument of a validator, of a transform and of a computed
#' default is a list of class `"option_values"`, named after the first name of
#' each argument, in which **any** name of an argument can be used with `[[`,
#' `[` or `$`: for `"vcf|v=s"`, `values[["vcf"]]`, `values[["v"]]` and
#' `values$v` are the same value, while `names(values)` and `length(values)`
#' report each argument once.
#'
#' ## Addressing a key of a hash
#'
#' A validator named `"arg$key"` is applied to one key of a hash, using the same
#' syntax as the `"arg$key"` specifications that describe the keys:
#'
#' ```r
#' argitect(
#'     "arg=i%{a=i, b=i}", "Hash.",
#'     validate = list(
#'         "arg$a" = validate_range(c(1, 10)),
#'         "arg$b" = validate_enum(c(1, 2, 3))
#'     )
#' )
#' ```
#'
#' The message names the key, e.g. `Option '--arg$a' should be between 1 and
#' 10`. This works for a declared key set and for a free hash (`arg=i%`), and for
#' scalar, positional and vector sub-arguments; a key that is not given is
#' skipped, like an argument that is not given. The name without `$`
#' (`list(arg = ...)`) still addresses the whole hash, whose value is a list.
#'
#' ## Single option validator
#' 
#' - `validate_enum()` checks that all values are in `all`;
#' - `validate_range()` checks that they lie inside `range`;
#' - `validate_pattern()` checks a regular expression; `validate_file()` and
#' - `validate_dir()` check paths (existence, readability, extension) and can
#'   create the directory; 
#' - `validate_genomic_regions()` checks that the value looks like a genomic
#'   region (`"chr1"`, `"chr1:1000"`, `"chr1:1000-2000"`, `"chr1:1000-"`,
#'   `"chr1:-2000"`), without changing its storage (it stays a character).
#' The file-format validators check the content rather than just the path:
#' `validate_fasta()`, `validate_fastq()`, `validate_vcf()`, `validate_bam()`
#' and `validate_gff()` look at the first records and at the header of the file,
#' `validate_gzip()` looks at the magic bytes (so a file named `x.gz` that is
#' plain text is refused), `validate_nonempty()` refuses empty files, and
#' `validate_checksum()` compares an MD5 checksum that is looked up next to the
#' file when `md5` is not given.
#'
#' - `validate_table()` checks that a table has the required columns with the
#'   expected types (it reads the table with [read.table()], the arguments of
#'   which can be given, e.g. `quote` or `comment.char`),;
#' - `validate_bed()` checks the first records of a BED file
#'   (at least three columns, numeric coordinates in order, and a valid strand).
#' 
#' ## Cross-argument validator
#' 
#' - `validate_group()` requires a group of options to be
#'   given together (the group is the argument the validator is attached to plus
#'   `names`, so `a = validate_group(c("a", "b", "c"))` and
#'   `a = validate_group(c("b", "c"))` both make `a`, `b` and `c` go together);
#' - `validate_exclude()` forbids giving them together;
#' - `validate_dependencies()` requires `other` to be given whenever this one
#'   is (but not the other way around); 
#' - `validate_le()` and `validate_ge()`
#'   compare this value with another argument; `validate_one_of()` requires at
#'   least one of the named arguments to be set;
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
#' # an invalid value is reported (here wrapped in try() so that the example
#' # does not stop with an error)
#' try(argitect(
#'     "genome=s", "Reference genome.",
#'     envir = new.env(), argv_str = "--genome hg100",
#'     validate = list(genome = validate_enum(c("hg19", "hg38")))
#' ))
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
        if(length(value) == 1 && length(all) && is.character(value) && is.character(all)) {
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
validate_group = function(names) {
    force(names)
    function(name, value, values) {
        # the group is the argument the validator is attached to plus `names`,
        # so `a = validate_group(c("a", "b", "c"))` and
        # `a = validate_group(c("b", "c"))` are the same; a concrete default
        # counts as present, while a NULL one does not
        names = resolve_names(names, values)
        grp = unique(c(name, names))
        # report the options in their declaration order
        grp = grp[order(match(grp, c(names(values), grp)))]
        unknown = setdiff(grp, names(values))
        if(length(unknown)) {
            stop_wrap("`validate_group()` refers to '", unknown[1],
                      "', which is not an argument.")
        }
        given = vapply(grp, function(nm) is_set(values[[nm]]), logical(1))
        if(all(given) || !any(given)) return(NULL)
        set = grp[given]
        missing = grp[!given]
        if(length(grp) == 2) {
            return(paste0("Option '", flag_name(set), "' requires option '",
                   flag_name(missing), "'."))
        }
        paste0(if(length(set) == 1) "Option " else "Options ",
               join_names(flag_name(set)),
               if(length(set) == 1) " requires " else " require ",
               if(length(missing) == 1) "option " else "options ",
               join_names(flag_name(missing)), ".")
    }
}

#' @rdname validate
#' @export
# the old name of validate_group(), kept for compatibility
validate_pair = validate_group

# "'a', 'b' and 'c'"
join_names = function(x) {
    n = length(x)
    if(n == 0) return("")
    x = paste0("'", x, "'")
    if(n == 1) return(x)
    if(n == 2) return(paste0(x[1], " and ", x[2]))
    paste0(paste0(x[-n], collapse = ", "), " and ", x[n])
}

#' @rdname validate
#' @export
validate_exclude = function(other) {
    force(other)
    f = function(name, value, values) {
        other = resolve_names(other, values)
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
    f = function(name, value, values) {
        if(!is_set(value)) return(NULL)
        other = resolve_names(other, values)
        missing = other[!vapply(other, function(o) is_set(values[[o]]), logical(1))]
        if(!length(missing)) return(NULL)
        paste0("Option '", flag_name(name), "' requires ",
               paste(flag_name(missing), collapse = ", "), ".")
    }
    # shown in the help message as "[requires --other]"
    attr(f, "constraint") = list(type = "require", other = other)
    f
}

#' @rdname validate
#' @export
validate_le = function(other) {
    force(other)
    function(name, value, values) {
        other = resolve_names(other, values)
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
        other = resolve_names(other, values)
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
        names = resolve_names(names, values)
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

# ============================================================
# file-format validators for common bioinformatics formats
# ============================================================

# the first `n` bytes of a file as integers (integer(0) when it cannot be read)
file_magic = function(path, n = 4) {
    con = file(path, "rb")
    on.exit(close(con), add = TRUE)
    suppressWarnings(as.integer(readBin(con, "raw", n)))
}

# is the file gzip-compressed? (checked by the magic bytes, not by the suffix)
is_gzip_file = function(path) {
    m = file_magic(path, 2)
    length(m) == 2 && identical(m, c(0x1fL, 0x8bL))
}

# is the file BGZF-compressed (the block-gzip format used by BAM/VCF)?
is_bgzf_file = function(path) {
    m = file_magic(path, 4)
    length(m) == 4 && identical(m, c(0x1fL, 0x8bL, 0x08L, 0x04L))
}

# the first `n` lines of a text file, transparently decompressing gzip
head_lines = function(path, n = 1000) {
    con = if(is_gzip_file(path)) gzfile(path, "rt") else file(path, "rt")
    on.exit(close(con), add = TRUE)
    suppressWarnings(readLines(con, n = n, warn = FALSE))
}

# the sibling index of a BAM/VCF, e.g. x.bam.bai, x.bai or x.csi
has_index = function(path) {
    cand = c(paste0(path, ".tbi"), paste0(path, ".csi"), paste0(path, ".bai"),
             sub("\\.(bam|vcf\\.gz|vcf)$", ".bai", path),
             sub("\\.(bam|vcf\\.gz|vcf)$", ".csi", path),
             sub("\\.(bam|vcf\\.gz|vcf)$", ".tbi", path))
    any(file.exists(cand))
}

# a message for the common "file missing" case, or NULL
missing_file_msg = function(name, path) {
    if(file.exists(path)) return(NULL)
    paste0("File '", path, "' given to option '", flag_name(name), "' does not exist.")
}

# check the compression of `path` against `gzip` (NULL: either is fine);
# returns a message or NULL
compression_msg = function(name, path, gzip) {
    if(is.null(gzip)) return(NULL)
    gz = is_gzip_file(path)
    if(isTRUE(gzip) && !gz) {
        return(paste0("File '", path, "' given to option '", flag_name(name),
                      "' should be gzip-compressed."))
    }
    if(isFALSE(gzip) && gz) {
        return(paste0("File '", path, "' given to option '", flag_name(name),
                      "' should not be gzip-compressed."))
    }
    NULL
}

#' @rdname validate
#' @export
validate_fasta = function(must_exist = TRUE, gzip = NULL, min_len = NULL, nlines = 1000) {
    force(must_exist); force(gzip); force(min_len); force(nlines)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(must_exist) {
                m = missing_file_msg(name, f)
                if(!is.null(m)) return(m)
            }
            if(!file.exists(f)) next
            m = compression_msg(name, f, gzip)
            if(!is.null(m)) return(m)
            lines = head_lines(f, nlines)
            if(length(lines) == 0 || !startsWith(lines[1], ">")) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' is not a FASTA file (it does not start with '>')."))
            }
            if(!is.null(min_len)) {
                seqs = lines[!startsWith(lines, ">")]
                seqs = seqs[nzchar(seqs)]
                if(length(seqs)) {
                    n = nchar(seqs[1])
                    if(n < min_len) {
                        return(paste0("The sequence in '", f, "' given to option '",
                            flag_name(name), "' is shorter than ", min_len, " (got ", n, ")."))
                    }
                }
            }
        }
        NULL
    }
}

#' @rdname validate
#' @export
validate_fastq = function(must_exist = TRUE, gzip = NULL, n_records = 100) {
    force(must_exist); force(gzip); force(n_records)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(must_exist) {
                m = missing_file_msg(name, f)
                if(!is.null(m)) return(m)
            }
            if(!file.exists(f)) next
            m = compression_msg(name, f, gzip)
            if(!is.null(m)) return(m)
            lines = head_lines(f, 4 * n_records)
            if(length(lines) == 0 || !startsWith(lines[1], "@")) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' is not a FASTQ file (the first line does not start with '@')."))
            }
            n = (length(lines) %/% 4) * 4
            if(n >= 4) {
                idx = seq(1, n, by = 4)
                if(!all(startsWith(lines[idx], "@"))) {
                    return(paste0("File '", f, "' given to option '", flag_name(name),
                                  "' is not a FASTQ file (a record does not start with '@')."))
                }
                seqs = lines[idx + 1]
                quals = lines[idx + 3]
                bad = which(nchar(seqs) != nchar(quals))
                if(length(bad)) {
                    return(paste0("File '", f, "' given to option '", flag_name(name),
                                  "' is not a FASTQ file (sequence and quality differ in length in record ",
                                  bad[1], ")."))
                }
            }
        }
        NULL
    }
}

#' @rdname validate
#' @export
validate_vcf = function(must_exist = TRUE, index = FALSE, nlines = 1000) {
    force(must_exist); force(index); force(nlines)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(must_exist) {
                m = missing_file_msg(name, f)
                if(!is.null(m)) return(m)
            }
            if(!file.exists(f)) next
            if(index && !has_index(f)) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' has no index (expected a .tbi or .csi file)."))
            }
            lines = head_lines(f, nlines)
            if(length(lines) == 0 || !any(startsWith(lines, "##fileformat=VCF"))) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' is not a VCF file (it has no '##fileformat=VCF' header)."))
            }
            h = lines[startsWith(lines, "#CHROM")]
            if(length(h) == 0) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' is not a VCF file (it has no '#CHROM' header line)."))
            }
            cols = strsplit(h[1], "\t", fixed = TRUE)[[1]]
            need = c("#CHROM", "POS", "ID", "REF", "ALT", "QUAL", "FILTER", "INFO")
            if(length(cols) < 8 || !identical(cols[1:8], need)) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' is not a VCF file (the header should start with '",
                              paste(need, collapse = "\t"), "')."))
            }
        }
        NULL
    }
}

#' @rdname validate
#' @export
validate_bam = function(must_exist = TRUE, index = FALSE) {
    force(must_exist); force(index)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(must_exist) {
                m = missing_file_msg(name, f)
                if(!is.null(m)) return(m)
            }
            if(!file.exists(f)) next
            if(index && !has_index(f)) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' has no index (expected a .bai or .csi file)."))
            }
            magic = tryCatch({
                con = gzfile(f, "rb")
                on.exit(close(con), add = TRUE)
                readBin(con, "raw", 4)
            }, error = function(e) raw(0))
            if(!identical(as.integer(magic), c(0x42L, 0x41L, 0x4dL, 0x01L))) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' is not a BAM file (it does not start with 'BAM\\1')."))
            }
        }
        NULL
    }
}

#' @rdname validate
#' @export
validate_gff = function(must_exist = TRUE, nlines = 1000) {
    force(must_exist); force(nlines)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(must_exist) {
                m = missing_file_msg(name, f)
                if(!is.null(m)) return(m)
            }
            if(!file.exists(f)) next
            lines = head_lines(f, nlines)
            lines = lines[nzchar(lines) & !startsWith(lines, "#")]
            if(length(lines) == 0) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' is not a GFF file (it has no records)."))
            }
            bad = NA_character_
            for(ln in lines) {
                cols = strsplit(ln, "\t", fixed = TRUE)[[1]]
                if(length(cols) != 9) { bad = ln; break }
                if(!cols[7] %in% c("+", "-", ".", "?")) { bad = ln; break }
                b = suppressWarnings(c(as.integer(cols[4]), as.integer(cols[5])))
                if(any(is.na(b)) || b[1] > b[2]) { bad = ln; break }
            }
            if(!is.na(bad)) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' is not a GFF file (bad record: '", bad, "')."))
            }
        }
        NULL
    }
}

#' @rdname validate
#' @export
validate_gzip = function(must_exist = TRUE, bgzf = FALSE) {
    force(must_exist); force(bgzf)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(must_exist) {
                m = missing_file_msg(name, f)
                if(!is.null(m)) return(m)
            }
            if(!file.exists(f)) next
            if(bgzf) {
                if(!is_bgzf_file(f)) {
                    return(paste0("File '", f, "' given to option '", flag_name(name),
                                  "' should be BGZF-compressed (bgzip)."))
                }
            } else if(!is_gzip_file(f)) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' should be gzip-compressed."))
            }
        }
        NULL
    }
}

#' @rdname validate
#' @export
validate_nonempty = function(must_exist = TRUE) {
    force(must_exist)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(must_exist) {
                m = missing_file_msg(name, f)
                if(!is.null(m)) return(m)
            }
            if(!file.exists(f)) next
            if(dir.exists(f)) {
                return(paste0("'", f, "' given to option '", flag_name(name),
                              "' is a directory, not a file."))
            }
            if(file.size(f) == 0) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' is empty."))
            }
        }
        NULL
    }
}

# look for a checksum of `path`: <path>.md5, <path>.md5sum, or an md5 file next
# to it that lists the file
find_checksum = function(path) {
    cand = c(paste0(path, ".md5"), paste0(path, ".md5sum"))
    for(f in cand) {
        if(file.exists(f)) {
            h = sub("[[:space:]].*$", "", readLines(f, n = 1, warn = FALSE))
            if(nzchar(h)) return(tolower(h))
        }
    }
    dir = dirname(path)
    base = basename(path)
    for(f in c(file.path(dir, "md5sum.txt"), file.path(dir, "checksums.md5"),
               file.path(dir, "MD5SUMS"), file.path(dir, "md5.txt"))) {
        if(!file.exists(f)) next
        lines = readLines(f, warn = FALSE)
        hit = grep(paste0("[[:space:]]", gsub("([.|()\\^{}+$*?\\[\\]])", "\\\\\\1", base), "$"),
                   lines)
        if(length(hit)) {
            h = sub("[[:space:]].*$", "", lines[hit[1]])
            if(nzchar(h)) return(tolower(h))
        }
    }
    NULL
}

#' @rdname validate
#' @export
validate_checksum = function(must_exist = TRUE) {
    force(must_exist)
    function(name, value) {
        if(is.null(value)) return(NULL)
        for(f in value) {
            if(must_exist) {
                m = missing_file_msg(name, f)
                if(!is.null(m)) return(m)
            }
            if(!file.exists(f)) next
            expected = find_checksum(f)
            if(is.null(expected)) {
                return(paste0("No checksum found for '", f, "' given to option '",
                              flag_name(name), "' (expected '", basename(f), ".md5')."))
            }
            got = unname(tools::md5sum(f))
            if(!identical(tolower(got), tolower(expected))) {
                return(paste0("File '", f, "' given to option '", flag_name(name),
                              "' has a wrong checksum (expected ", expected, ", got ", got, ")."))
            }
        }
        NULL
    }
}
