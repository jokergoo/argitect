test_that("write_stdout and read_stdin pass an R object through a pipe", {
    d = tempfile("argitect_io_")
    dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    f1 = file.path(d, "step1.R")
    f2 = file.path(d, "step2.R")
    writeLines(c(
        "library(argitect)",
        "write_stdout(list(a = 1:3, b = 'x', c = TRUE))"
    ), f1)
    writeLines(c(
        "library(argitect)",
        "x = read_stdin()",
        "cat(identical(x, list(a = 1:3, b = 'x', c = TRUE)), '\\n', sep = '')"
    ), f2)

    out = system(paste(
        shQuote(rscript_bin()), shQuote(f1), "|",
        shQuote(rscript_bin()), shQuote(f2)
    ), intern = TRUE)
    expect_identical(out, "TRUE")
})

test_that("read_stdin accepts ASCII serialization with CRLF line endings", {
    d = tempfile("argitect_io_crlf_")
    dir.create(d)
    on.exit(unlink(d, recursive = TRUE), add = TRUE)
    f1 = file.path(d, "step1.R")
    f2 = file.path(d, "step2.R")
    writeLines(c(
        "library(argitect)",
        "txt = rawToChar(serialize(list(a = 1:3), NULL, ascii = TRUE))",
        "cat(gsub('\\n', '\\r\\n', txt, fixed = TRUE))"
    ), f1)
    writeLines(c(
        "library(argitect)",
        "x = read_stdin()",
        "cat(identical(x, list(a = 1:3)), '\\n', sep = '')"
    ), f2)

    out = system(paste(
        shQuote(rscript_bin()), shQuote(f1), "|",
        shQuote(rscript_bin()), shQuote(f2)
    ), intern = TRUE)
    expect_identical(out, "TRUE")
})
