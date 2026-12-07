test_that("a trailing ? makes an argument optional", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    # omitted: no error, no variable
    e = new.env()
    expect_error(argitect("vcf=s?", "VCF.", envir = e, argv_str = ""), NA)
    expect_null(e$vcf)

    # given: the value is exported
    e = new.env()
    argitect("vcf=s?", "VCF.", envir = e, argv_str = "--vcf a.vcf")
    expect_equal(e$vcf, "a.vcf")

    # works for the other modes too
    e = new.env()
    argitect("min=i?", "Min.", envir = e, argv_str = "--min 3")
    expect_equal(e$min, 3L)

    e = new.env()
    argitect("min=i?", "Min.", envir = e, argv_str = "")
    expect_null(e$min)

    e = new.env()
    argitect("flag!?", "Flag.", envir = e, argv_str = "")
    # a logical option always defaults to FALSE, even when it is optional
    expect_false(e$flag)

    e = new.env()
    argitect("flag!?", "Flag.", envir = e, argv_str = "--flag")
    expect_true(e$flag)

    # "?" only makes the option non-mandatory: a variable of the same name is
    # still used as its default, like for any other option
    e = new.env(); e$vcf = "from_env"
    argitect("vcf?=s", "VCF.", envir = e, argv_str = "")
    expect_equal(e$vcf, "from_env")

    # and the command line still wins
    argitect("vcf?=s", "VCF.", envir = e, argv_str = "--vcf a.vcf")
    expect_equal(e$vcf, "a.vcf")

    # the default is type checked against the specification
    e = new.env(); e$min = "not a number"
    expect_error(argitect("min?=i", "Min.", envir = e, argv_str = ""),
        "should be integer")

    # a variable that is NULL leaves the argument truly optional
    e = new.env(); e$vcf = NULL
    argitect("vcf?=s", "VCF.", envir = e, argv_str = "")
    expect_null(e$vcf)
})

test_that("? makes mutual exclusion usable for non-logical options", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    spec = function(argv) argitect("vcf=s?", "VCF.", "bam=s?", "BAM.",
        envir = new.env(), argv_str = argv,
        validate = list(vcf = validate_exclude("bam")))

    expect_error(spec(""), NA)
    expect_error(spec("--vcf a.vcf"), NA)
    expect_error(spec("--bam b.bam"), NA)
    expect_error(spec("--vcf a.vcf --bam b.bam"), "cannot be used together")

    spec2 = function(argv) argitect("r1=s?", "R1.", "r2=s?", "R2.",
        envir = new.env(), argv_str = argv,
        validate = list(r1 = validate_pair("r2")))

    expect_error(spec2(""), NA)
    expect_error(spec2("--r1 a.fq --r2 b.fq"), NA)
    expect_error(spec2("--r1 a.fq"), "requires option")
})

test_that("? is shown in the help message", {
    old = options(cli.num_colors = 1); on.exit(options(old))

    out = capture.output(argitect("vcf=s?", "VCF.", "number=i", "N.",
        envir = new.env(), argv_str = "--help"))
    expect_true(any(grepl("[optional]", out, fixed = TRUE)))
})
