test_that("@export_json=stdout / yaml print the effective parameters", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) argitect("number=i?", "N.", "genome=s?", "G.",
        "tag=s@?", "T.", envir = new.env(), argv_str = argv)

    out = capture.output(spec("--number 4 --genome hg19 --tag a b @export_json=stdout"))
    txt = paste(out, collapse = "\n")
    expect_match(txt, "\"number\": 4", fixed = TRUE)
    expect_match(txt, "\"genome\": \"hg19\"", fixed = TRUE)
    expect_match(txt, "\"a\"")

    out = capture.output(spec("--number 4 @export_yaml=stdout"))
    txt = paste(out, collapse = "\n")
    expect_match(txt, "number: 4")

    # omitted optional arguments appear as null
    out = capture.output(spec("@export_json=stdout"))
    expect_match(paste(out, collapse = "\n"), "\"genome\": null", fixed = TRUE)
})

test_that("@export=<file> writes the parameters", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) argitect("number=i?", "N.", "tag=s@?", "T.",
        envir = new.env(), argv_str = argv)

    f = tempfile(fileext = ".json")
    spec(paste0("--number 4 --tag a b @export_json=", f))
    txt = paste(readLines(f), collapse = "\n")
    expect_match(txt, "\"number\": 4", fixed = TRUE)
    expect_match(txt, "\"a\"", fixed = TRUE)

    f = tempfile(fileext = ".yaml")
    spec(paste0("--number 4 @export_yaml=", f))
    expect_match(paste(readLines(f), collapse = "\n"), "number: 4")

    # "@export" is an alias of "@export_json"
    f = tempfile(fileext = ".yaml")
    spec(paste0("--number 4 @export=", f))
    expect_match(paste(readLines(f), collapse = "\n"), "\"number\": 4", fixed = TRUE)
})

test_that("@export can be combined with @import_json= and rejects a missing value", {
    skip_if_not_installed("jsonlite")

    old = options(cli.num_colors = 1); on.exit(options(old))

    cfg = tempfile(fileext = ".json")
    writeLines('{"number": 7, "genome": "mm10"}', cfg)
    out_file = tempfile(fileext = ".json")

    argitect("number=i?", "N.", "genome=s?", "G.", envir = new.env(),
        argv_str = paste0("@import_json=", cfg, " @export_json=", out_file))
    expect_match(paste(readLines(out_file), collapse = "\n"), "\"number\": 7", fixed = TRUE)

    expect_error(argitect("number=i?", "N.", envir = new.env(),
        argv_str = "--number 4 @export_json="), "needs a value")
})

test_that("templates can be generated with @template_*=stdout", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        out = capture.output(argitect("counts=s?", "Count matrix.",
            "threads=i?", "Threads.", "genome=s?", "Genome.",
            envir = new.env(), argv_str = argv,
            validate = list(
                counts = validate_file(must_exist = FALSE, extensions = ".tsv"),
                threads = validate_range(c(1, 64)),
                genome = validate_enum(c("hg19", "hg38")))))
        paste(out, collapse = "\n")
    }

    sch = spec("@template_nf_core=stdout")
    expect_match(sch, "\"$schema\"", fixed = TRUE)
    expect_match(sch, "\"minimum\": 1", fixed = TRUE)
    expect_match(sch, "\"hg19\"", fixed = TRUE)

    xml = spec("@template_galaxy=stdout")
    expect_match(xml, "<tool ", fixed = TRUE)
    expect_match(xml, 'type="select"', fixed = TRUE)
    expect_match(xml, 'type="data" format="tsv"', fixed = TRUE)

    smk = spec("@template_snakemake=stdout")
    expect_match(smk, "rule tool:", fixed = TRUE)
    expect_match(smk, "config.get(", fixed = TRUE)

    nf = spec("@template_nextflow=stdout")
    expect_match(nf, "process TOOL {", fixed = TRUE)
    expect_match(nf, "params {", fixed = TRUE)
})

test_that("@import= / @export= and their aliases cover json and yaml", {
    skip_if_not_installed("jsonlite")
    skip_if_not_installed("yaml")

    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        e = new.env()
        argitect("number=i?", "N.", "name=s?", "S.", envir = e, argv_str = argv)
        e
    }

    # @export = @export_json, @import = @import_json
    f = tempfile(fileext = ".json")
    spec(paste0("--number 4 @export=", f))
    e = spec(paste0("@import=", f))
    expect_equal(e$number, 4L)

    # yaml round trip
    f = tempfile(fileext = ".yaml")
    spec(paste0("--name abc @export_yaml=", f))
    e = spec(paste0("@import_yaml=", f))
    expect_equal(e$name, "abc")

    # an unknown template name is reported
    expect_error(spec("@template_nope=x"), "Unknown '@' directive")
})

test_that("@show_directives prints the directive help", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        out = capture.output(argitect("a=s?", "A.", envir = new.env(), argv_str = argv))
        paste(out, collapse = "\n")
    }

    txt = spec("@show_directives")
    expect_match(txt, "@import_json=file", fixed = TRUE)
    expect_match(txt, "@show_directives  (alias: @show)", fixed = TRUE)
    # "@show" is an alias of "@show_directives"
    expect_identical(spec("@show"), txt)
    expect_match(txt, "@export_yaml[=file]", fixed = TRUE)
    expect_match(txt, "@template_galaxy[=file]", fixed = TRUE)
    expect_match(txt, "abbreviated", fixed = TRUE)

    # a bare abbreviation is not a directive (it would be a value)
    expect_error(argitect("a=s?", "A.", envir = new.env(), argv_str = "@show_d"),
        "Unexpected positional")

    # it takes no value
    expect_error(argitect("a=s?", "A.", envir = new.env(),
        argv_str = "@show_directives=out.txt"), "does not take a value")
})

test_that("directive names can be abbreviated", {
    skip_if_not_installed("jsonlite")

    old = options(cli.num_colors = 1); on.exit(options(old))

    cfg = tempfile(fileext = ".json")
    writeLines('{"a": "x"}', cfg)

    e = new.env()
    argitect("a=s?", "A.", envir = e, argv_str = paste0("@import_j=", cfg))
    expect_equal(e$a, "x")

    e = new.env()
    argitect("a=s?", "A.", envir = e, argv_str = paste0("@import=", cfg))
    expect_equal(e$a, "x")

    out = tempfile(fileext = ".json")
    out2 = capture.output(argitect("a=s?", "A.", envir = new.env(),
        argv_str = paste0("--a y @export_j=", out)))
    expect_match(paste(readLines(out), collapse = "\n"), "\"a\": \"y\"", fixed = TRUE)

    # an ambiguous abbreviation is reported
    expect_error(argitect("a=s?", "A.", envir = new.env(), argv_str = "@temp=x"),
        "ambiguous")
    expect_error(argitect("a=s?", "A.", envir = new.env(), argv_str = "@nosuch_directive=x"),
        "Unexpected positional")
})

test_that("@template_nf_core writes an nf-core style schema", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    out = capture.output(argitect("input=s", "Input file.", "outdir=s?", "Output dir.",
        "threads=i?", "Threads.", "genome=s?", "Genome.",
        envir = new.env(), argv_str = "@template_nf_core=stdout",
        validate = list(
            input = validate_file(must_exist = FALSE),
            outdir = validate_dir(must_exist = FALSE),
            threads = validate_range(c(1, 64)),
            genome = validate_enum(c("hg19", "hg38")))))
    txt = paste(out, collapse = "\n")
    expect_match(txt, "\"$defs\"", fixed = TRUE)
    expect_match(txt, "\"input_output_options\"", fixed = TRUE)
    expect_match(txt, "\"format\": \"file-path\"", fixed = TRUE)
    expect_match(txt, "\"format\": \"directory-path\"", fixed = TRUE)
    expect_match(txt, "\"allOf\"", fixed = TRUE)
    expect_match(txt, "\"required\": [", fixed = TRUE)
})

test_that("@template_cwl and @wrapper write a workflow tool and a wrapper", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        out = capture.output(argitect("counts=s", "Count matrix.",
            "threads=i?", "Threads.", "verbose+|v", "Verbose.",
            "genome=s?", "Genome.", envir = new.env(), argv_str = argv,
            validate = list(counts = validate_file(must_exist = FALSE),
                            genome = validate_enum(c("hg19", "hg38")))))
        paste(out, collapse = "\n")
    }

    cwl = spec("@template_cwl=stdout")
    expect_match(cwl, "cwlVersion:", fixed = TRUE)
    expect_match(cwl, "class: CommandLineTool", fixed = TRUE)
    expect_match(cwl, "type: File", fixed = TRUE)
    expect_match(cwl, "prefix: --threads", fixed = TRUE)
    expect_match(cwl, "one of: hg19, hg38", fixed = TRUE)

    wr = spec("@wrapper=stdout")
    if(.Platform$OS.type == "windows") {
        expect_match(wr, "@echo off", fixed = TRUE)
        expect_match(wr, "Rscript --vanilla", fixed = TRUE)
        expect_match(wr, "%*", fixed = TRUE)
    } else {
        expect_match(wr, "#!/usr/bin/env bash", fixed = TRUE)
        expect_match(wr, "exec Rscript --vanilla", fixed = TRUE)
        expect_match(wr, "\"$@\"", fixed = TRUE)
    }
})

test_that("export, template and wrapper directives default to stdout", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        out = capture.output(argitect("num=i", "Num.", "s=s?", "S.",
            envir = new.env(), argv_str = argv))
        paste(out, collapse = "\n")
    }

    expect_match(spec("--num 3 @export_json"), "\"num\": 3", fixed = TRUE)
    expect_match(spec("--num 3 @export_yaml"), "num: 3", fixed = TRUE)
    expect_match(spec("@template_nf_core"), "\"$schema\"", fixed = TRUE)
    expect_match(spec("@template_galaxy"), "<tool ", fixed = TRUE)
    expect_match(spec("@wrapper"), "Rscript", fixed = TRUE)

    # an import still needs a file
    expect_error(argitect("n=i?", "N.", envir = new.env(), argv_str = "@import_json"),
        "needs a file")
})

test_that("a bare directive is only taken when it is the last token", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) {
        e = new.env()
        out = capture.output(invisible(argitect("foo=s@", "Foo.",
            envir = e, argv_str = argv)))
        list(foo = if(exists("foo", envir = e, inherits = FALSE)) e$foo else NULL,
             out = paste(out, collapse = "\n"))
    }

    # last and exact: a directive; "a" is the only value
    r = spec("--foo a @export")
    expect_match(r$out, "\"foo\": \"a\"", fixed = TRUE)

    # not last: a plain value
    expect_equal(spec("--foo a @export b")$foo, c("a", "@export", "b"))

    # escaped: a literal string even when it is the last token
    expect_equal(spec("--foo a \\@export")$foo, c("a", "@export"))

    # a prefix is not a directive, so it is a value
    expect_equal(spec("--foo a @exp")$foo, c("a", "@exp"))
})

test_that("@export writes every parameter, including defaults", {
    skip_if_not_installed("jsonlite")

    old = options(cli.num_colors = 1); on.exit(options(old))

    # a default from the calling environment, a logical default, an optional
    # argument that was not given and a counting default
    e = list2env(list(cutoff = 0.05))
    out = capture.output(argitect(
        "cutoff=f", "Cutoff.",
        "verbose!", "Verbose.",
        "vcf?=s", "VCF.",
        "count+", "Count.",
        envir = e, argv_str = "@export_json"))
    js = jsonlite::fromJSON(paste(out, collapse = "\n"))
    expect_equal(js$cutoff, 0.05)
    expect_false(js$verbose)
    expect_true(is.null(js$vcf))
    expect_equal(js$count, 0L)

    # the default of a logical sub-argument is filled in
    e = new.env()
    out = capture.output(argitect("arg=%{foo=i, bar!}", "A.",
        envir = e, argv_str = "--arg foo=1 @export_json"))
    js = jsonlite::fromJSON(paste(out, collapse = "\n"))
    expect_equal(js$arg$foo, 1L)
    expect_false(js$arg$bar)

    # a hash default is merged with what the command line gives
    e = list2env(list(arg = list(foo = 9L, bar = 7L)))
    out = capture.output(argitect("arg?=%{foo=i, bar=i}", "A.",
        envir = e, argv_str = "--arg foo=1 @export_json"))
    js = jsonlite::fromJSON(paste(out, collapse = "\n"))
    expect_equal(js$arg$foo, 1L)
    expect_equal(js$arg$bar, 7L)
})
