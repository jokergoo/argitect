
# ============================================================
# User-supplied transforms for parsed values
# ============================================================
#
# `argitect(transform = list(input = transform_glob()))`
# Each element is a function called as f(name, value) that returns the new
# value of that argument. Transforms run after parsing and before validation,
# so validators always see the final values.

# run the transforms after parsing, before validation
run_transforms = function(transforms, arguments) {
    if(length(transforms) == 0) return(invisible(NULL))
    if(!is.list(transforms) || is.null(names(transforms)) ||
       any(!nzchar(names(transforms)))) {
        stop_wrap("`transform` should be a named list, e.g. ",
                  "list(input = transform_glob()).")
    }

    # the effective values of all arguments, so that a transform can derive its
    # own value from another one
    all_values = lapply(arguments, function(a) if(is.null(a$value)) a$default else a$value)
    names(all_values) = names(arguments)
    all_values = new_option_values(all_values, arguments)

    # iterate by position, so that several transforms for the same argument are
    # applied in the order they are given
    for(i in seq_along(transforms)) {
        nm = names(transforms)[i]
        # the name may be any of the argument's names, since aliases are unique
        cn = canonical_name(nm, arguments)
        if(is.null(cn)) {
            stop_wrap("`transform` refers to '", nm, "', which is not an argument.")
        }
        nm = cn
        f = transforms[[i]]
        if(!is.function(f)) {
            stop_wrap("`transform$", nm, "` should be a function (use transform_*()).")
        }
        # a transform may declare a third argument to see the other values,
        # e.g. a transform that derives its value from another option
        if("values" %in% names(formals(f)) || length(formals(f)) >= 3) {
            arguments[[nm]]$value = f(nm, arguments[[nm]]$value, all_values)
        } else {
            arguments[[nm]]$value = f(nm, arguments[[nm]]$value)
        }
    }
    invisible(NULL)
}

#' @param ... For `transform_compose()`, two or more transform functions (as
#'   returned by the other `transform_*()` functions, or functions of
#'   `(name, value)`).
#'
#' @rdname transform
#' @export
transform_compose = function(...) {
    fs = list(...)
    for(f in fs) {
        if(!is.function(f)) {
            stop_wrap("`transform_compose()` takes transform functions, e.g. ",
                      "transform_compose(transform_trim(), transform_upper()).")
        }
    }
    force(fs)
    function(name, value, values = NULL) {
        for(f in fs) {
            # a member of the chain may also look at the other arguments
            value = if("values" %in% names(formals(f)) || length(formals(f)) >= 3) {
                f(name, value, values)
            } else {
                f(name, value)
            }
        }
        value
    }
}

# does the string contain a shell wildcard?
has_wildcard = function(x) {
    grepl("*", x, fixed = TRUE) | grepl("?", x, fixed = TRUE) |
        grepl("[", x, fixed = TRUE)
}

#' Transforms for parsed argument values
#'
#' @description
#' `argitect(transform = ...)` takes a named list of transform functions, one
#' for each argument, that are called after parsing and before validation.
#'
#' @param extensions Only keep files with these extensions, e.g. `c(".bam",
#'   ".cram")`. `NULL` keeps everything.
#' @param must_match Whether a pattern that matches no file is an error.
#' @param unique Whether to remove duplicated values.
#' @param pattern,replacement A regular expression and its replacement, passed
#'   to [`gsub()`].
#'
#' @return A function to be used in the `transform` list of [`argitect()`].
#'
#' @details
#' 
#' ## Range transform
#' 
#' - `transform_glob()` expands shell wildcards (`"*"`, `"?"`, `"[...]"`) into
#'   the matching file names with [`Sys.glob()`]; values without a wildcard are
#'   kept as they are (whether they exist is checked by [`validate_file()`]).
#' - `transform_range()` expands `"1-7"` into `1, 2, ..., 7` and `"chr1-chr7"`
#'   into `chr1, ..., chr7`. A reversed range (`"7-1"`)
#'   and leading zeros (`"01-07"`) are accepted. For an integer or numeric vector
#'   (`foo=i@`), the range is expanded during parsing, so `--foo 1-10` gives
#'   `1:10` with or without `transform_range()`.
#'
#' ## Transforms that look at other arguments
#'
#' A transform is a function of `(name, value)`, or of `(name, value, values)`
#' when it needs the values of the other arguments. The second form makes it
#' possible to derive a default from the command line, e.g. an output file that
#' should sit next to the input:
#'
#' ```r
#' argitect(
#'     "input=s",  "Input file.",
#'     "output?=s", "Output file.",
#'     transform = list(output = function(name, value, values) {
#'         if(!is.null(value)) return(value)          # the command line wins
#'         if(is.null(values[["input"]])) return(NULL)
#'         file.path(dirname(values[["input"]]), "out.txt")
#'     })
#' )
#' ```
#'
#' `--input /data/a.txt` without `--output` then gives
#' `output = "/data/out.txt"`. The same works with `transform_compose()`; a
#' transform that declares a third argument is called with the effective values
#' of all arguments (their defaults included), the same way a validator is, and
#' any name or alias of an argument can be used to look a value up.
#'
#' ## Text transform
#' 
#' - `transform_unit()` turns a value with a unit into a number, e.g. `"1.5G"`
#'   into `1610612736` bytes (`to = "bytes"`, `base = 1024`) or `"30min"` into
#'   `1800` seconds (`to = "seconds"`),
#' - `transform_natural_sort()` sorts values so that `"s2"` comes before
#'   `"s10"`,
#' - `transform_add_prefix()` prepends `prefix` to the values that do not
#'   start with it already (`ignore.case` makes the check case-insensitive),
#' - `transform_upper()` and `transform_lower()` change the case,
#' - `transform_trim()` removes surrounding whitespace,
#' - `transform_replace()` substitutes a regular expression,
#' - `transform_normalize_path()` turns paths into absolute ones (paths that
#'   do not exist are returned unchanged); `transform_sort()` and
#' - `transform_unique()` sort and deduplicate; 
#' - `transform_chr_sort()` sorts
#'   chromosomes in the conventional genomic order (`1, 2, ..., 10, X, Y, M`,
#'   with the `prefix` allowed and stripped case-insensitively, and the remaining
#'   names afterwards), where `prefix` is `"chr"` by default.
#' 
#' An argument can have more than one transform: `transform_compose()` chains
#' them in the order given, e.g.
#' 
#' ```
#' transform = list(
#'     name = transform_compose(
#'         transform_trim(), 
#'         transform_upper()
#'     )
#' )
#' ```
#' 
#' applies `transform_trim()` first and `transform_upper()` second. Several
#' entries with the same name in the list (`list(name = f1, name = f2)`) are
#' also applied in order, but `transform_compose()` is clearer.
#'
#' @examples
#' # range expansion
#' e = new.env()
#' argitect("chr=s@", "Chromosomes.", 
#'     envir = e, argv_str = "--chr 1-3 X",
#'     transform = list(chr = transform_range()))
#' e$chr
#'
#' # wildcard expansion (here against the current directory, no R script)
#' e = new.env()
#' argitect("input=s@", "Input files.", 
#'     envir = e, argv_str = "--input *.R",
#'     transform = list(input = transform_glob(must_match = FALSE)))
#' e$input
#'
#' @name transform
NULL

#' @rdname transform
#' @export
transform_glob = function(extensions = NULL, must_match = TRUE, unique = TRUE) {
    force(extensions); force(must_match); force(unique)
    function(name, value) {
        if(is.null(value)) return(NULL)
        out = character(0)
        for(v in value) {
            if(has_wildcard(v)) {
                hits = Sys.glob(v)
                if(length(hits) == 0) {
                    if(must_match) {
                        stop_wrap("Pattern '", v, "' given to option '",
                                  flag_name(name), "' matched no file.")
                    }
                    next
                }
                out = c(out, hits)
            } else {
                out = c(out, v)
            }
        }
        if(!is.null(extensions)) {
            out = out[endsWith(tolower(out), tolower(extensions))]
        }
        if(unique) out = unique(out)
        out
    }
}

# escape the regular expression metacharacters of a literal string
regex_escape = function(x) {
    gsub("([][{}()*+?.^$|\\\\])", "\\\\\\1", x)
}

#' @param to For `transform_unit()`, the kind of unit to convert: `"bytes"`
#'   (`"1.5G"`, `"10MB"`, `"512k"`) or `"seconds"` (`"30min"`, `"2h"`, `"1d"`).
#' @param base For `transform_unit()`, the size of one `k` (default 1024, i.e.
#'   `k` is a kibibyte).
#' @param ignore.case For `transform_add_prefix()`, whether the prefix is
#'   matched case-insensitively; the values that already start with it are then
#'   rewritten with the prefix as it is given here (`"CHR1"` becomes `"chr1"`).
#' @param prefix For `transform_add_prefix()`, `transform_range()` and
#'   `transform_chr_sort()`, the prefix
#'   of a chromosome name (or more general, the sequence name, default `"chr"`). It is matched case-insensitively
#'   in `transform_range()` and can be set to another value (e.g. `"chrom"`) or
#'   to `""` for a genome whose chromosomes have no prefix.
#'
#' @rdname transform
#' @export
transform_range = function(unique = TRUE, prefix = "chr") {
    force(unique); force(prefix)
    # "(chr)?1-(chr)?3": the prefix is optional on both sides and is matched
    # case-insensitively, so "CHR1-CHR3" works as well
    rx = paste0("^(", regex_escape(prefix), ")?([0-9]+)-(",
                regex_escape(prefix), ")?([0-9]+)$")
    function(name, value) {
        if(is.null(value)) return(NULL)
        # an integer or numeric vector has already been expanded during
        # parsing ("--foo 1-10" for "foo=i@"), so it is returned unchanged
        if(is.numeric(value)) return(if(unique) unique(value) else value)
        out = character(0)
        changed = FALSE
        for(v in value) {
            m = regmatches(v, regexec(rx, v, ignore.case = TRUE))[[1]]
            if(length(m) == 5) {
                p = if(nzchar(m[2])) m[2] else if(nzchar(m[4])) m[4] else ""
                out = c(out, paste0(p, seq(as.integer(m[3]), as.integer(m[5]))))
                changed = TRUE
            } else {
                out = c(out, v)
            }
        }
        # nothing was a range: keep the value as it is
        if(!changed) return(if(unique) unique(value) else value)
        if(unique) out = unique(out)
        out
    }
}


#' @rdname transform
#' @export
transform_upper = function() {
    function(name, value) {
        if(is.null(value)) return(NULL)
        toupper(value)
    }
}

#' @rdname transform
#' @export
transform_unit = function(to = c("bytes", "seconds"), base = 1024) {
    to = match.arg(to)
    force(to); force(base)
    if(to == "bytes") {
        mult = c(b = 1, k = base, m = base^2, g = base^3, t = base^4, p = base^5)
        pat = "^([+-]?[0-9.]+([eE][+-]?[0-9]+)?)[[:space:]]*([a-z]*)$"
    } else {
        mult = c(s = 1, sec = 1, m = 60, min = 60, h = 3600, hr = 3600,
                 hour = 3600, d = 86400, day = 86400)
        pat = "^([+-]?[0-9.]+([eE][+-]?[0-9]+)?)[[:space:]]*([a-z]*)$"
    }
    function(name, value) {
        if(is.null(value)) return(NULL)
        if(is.numeric(value)) return(value)
        out = vapply(value, function(v) {
            v = trimws(tolower(v))
            m = regmatches(v, regexec(pat, v))[[1]]
            if(length(m) == 0) {
                stop_wrap("Value '", v, "' given to option '", flag_name(name),
                          "' is not a ", to, " with a unit (e.g. '",
                          if(to == "bytes") "1.5G" else "30min", "').")
            }
            n = suppressWarnings(as.numeric(m[2]))
            if(is.na(n)) {
                stop_wrap("Value '", v, "' given to option '", flag_name(name),
                          "' is not a number.")
            }
            u = m[4]
            # "kb", "MB" and "GiB" all mean the same as "k", "m" and "g"
            u = sub("(i)?b$", "", u)
            if(!nzchar(u)) return(n)
            if(!u %in% names(mult)) {
                stop_wrap("Unknown unit '", u, "' in '", v, "' for option '",
                          flag_name(name), "' (use ",
                          paste(names(mult), collapse = ", "), ").")
            }
            n * unname(mult[u])
        }, numeric(1), USE.NAMES = FALSE)
        out
    }
}

#' @rdname transform
#' @export
transform_natural_sort = function() {
    # pad the runs of digits with zeros, so that "s2" sorts before "s10"
    key = function(x) {
        vapply(x, function(s) {
            m = gregexpr("[0-9]+", s)[[1]]
            if(m[1] == -1) return(s)
            g = regmatches(s, list(m))[[1]]
            regmatches(s, list(m)) = list(sprintf("%010s", g))
            gsub(" ", "0", s)
        }, character(1))
    }
    function(name, value) {
        if(is.null(value)) return(NULL)
        value[order(key(value))]
    }
}

#' @rdname transform
#' @export
transform_add_prefix = function(prefix, ignore.case = FALSE) {
    force(prefix); force(ignore.case)
    n = nchar(prefix)
    function(name, value) {
        if(is.null(value)) return(NULL)
        head = substr(value, 1, n)
        has = if(ignore.case) tolower(head) == tolower(prefix) else head == prefix
        # a value that already starts with the prefix is rewritten with the
        # prefix given here, so ignore.case = TRUE also normalises its case
        if(ignore.case) {
            ifelse(has, paste0(prefix, substring(value, n + 1)),
                        paste0(prefix, value))
        } else {
            ifelse(has, value, paste0(prefix, value))
        }
    }
}

#' @rdname transform
#' @export
transform_lower = function() {
    function(name, value) {
        if(is.null(value)) return(NULL)
        tolower(value)
    }
}

#' @rdname transform
#' @export
transform_trim = function() {
    function(name, value) {
        if(is.null(value)) return(NULL)
        trimws(value)
    }
}

#' @rdname transform
#' @export
transform_replace = function(pattern, replacement) {
    force(pattern); force(replacement)
    function(name, value) {
        if(is.null(value)) return(NULL)
        gsub(pattern, replacement, value)
    }
}

#' @rdname transform
#' @export
transform_normalize_path = function() {
    function(name, value) {
        if(is.null(value)) return(NULL)
        normalizePath(value, mustWork = FALSE)
    }
}

#' @rdname transform
#' @export
transform_sort = function() {
    function(name, value) {
        if(is.null(value)) return(NULL)
        sort(value)
    }
}

#' @rdname transform
#' @export
transform_unique = function() {
    function(name, value) {
        if(is.null(value)) return(NULL)
        unique(value)
    }
}



#' @rdname transform
#' @export
transform_chr_sort = function(prefix = "chr") {
    force(prefix)
    function(name, value) {
        if(is.null(value)) return(NULL)
        value[order(chr_group(value, prefix), chr_key(value, prefix))]
    }
}

# strip the chromosome prefix ("chr" by default) from a chromosome name
chr_strip = function(x, prefix = "chr") {
    if(!nzchar(prefix)) return(x)
    sub(paste0("^", regex_escape(prefix)), "", x, ignore.case = TRUE)
}

# group of a chromosome name: numeric (1), X (2), Y (3), M/MT (4), other (5)
chr_group = function(x, prefix = "chr") {
    y = chr_strip(x, prefix)
    num = suppressWarnings(as.numeric(y))
    ifelse(!is.na(num), 1L,
        ifelse(toupper(y) == "X", 2L,
        ifelse(toupper(y) == "Y", 3L,
        ifelse(toupper(y) %in% c("M", "MT"), 4L, 5L))))
}

# a sortable key within a group
chr_key = function(x, prefix = "chr") {
    y = chr_strip(x, prefix)
    num = suppressWarnings(as.numeric(y))
    ifelse(!is.na(num), sprintf("%020.0f", num), toupper(y))
}
