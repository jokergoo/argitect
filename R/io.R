#' Write and read R objects on standard input and output
#'
#' @description
#' \code{write_stdout()} serializes an R object and writes it to standard
#' output so that it can be read by \code{read_stdin()} in another R process.
#' \code{read_stdin()} reads the complete standard input and restores the R
#' object.
#'
#' @param x An R object.
#'
#' @return
#' \code{write_stdout()} returns \code{NULL}, invisibly.
#' \code{read_stdin()} returns the unserialized R object.
#'
#' @details
#' On Unix-alike platforms \code{write_stdout()} writes the object in R's
#' binary serialization format. On Windows, where the standard output
#' connection is text-only, it first looks for \code{powershell.exe} (or
#' \code{pwsh.exe}) and uses PowerShell to copy standard input to standard
#' output in binary mode. If PowerShell is not available, the object is
#' serialized in ASCII form and written directly to \code{stdout()} in text
#' mode.
#'
#' @examples
#' \dontrun{
#' # step1.R
#' library(argitect)
#' write_stdout(iris[1:4, ])
#'
#' # step2.R
#' library(argitect)
#' print(read_stdin())
#'
#' # Rscript step1.R | Rscript step2.R
#' }
#'
#' @rdname write_stdout
#' @export
write_stdout = function(x) {
    if(.Platform$OS.type == "windows") {
        ps = powershell_bin()
        if(!is.null(ps)) {
            # PowerShell copies its standard input to standard output in
            # binary mode, so the binary serialization can be streamed.
            # Use the executable name (resolved through PATH) rather than
            # the full path: pipe() runs cmd.exe /c, and a command starting
            # with a quoted path can have its outer quotes stripped by
            # cmd.exe, corrupting the quoting of the -Command argument.
            cmd = paste(
                sub("^.*[/\\\\]", "", ps),
                "-NoProfile -NonInteractive -Command",
                shQuote(
                    "[Console]::OpenStandardInput().CopyTo([Console]::OpenStandardOutput())",
                    type = "cmd"
                )
            )
            con = pipe(cmd, "wb")
            on.exit(close(con), add = TRUE)
            serialize(x, con)
        } else {
            # stdout() is a text connection on Windows. Write the ASCII
            # serialization directly to stdout in text mode. No external tool
            # is involved.
            serialize(x, stdout(), ascii = TRUE)
            flush(stdout())
        }
    } else {
        con = pipe("cat", "wb")
        on.exit(close(con), add = TRUE)
        serialize(x, con)
    }
    invisible(NULL)
}

#' @rdname write_stdout
#' @param mode If the reading mode is `"test"`, `readLines()` is internally used.
#' @param encoding Encoding of the text to read.
#' @export
read_stdin = function(mode = c("binary", "text"), encoding = getOption("encoding")) {

    mode = match.arg(mode)[1]

    if(mode == "binary") {
        con = file("stdin", "rb")
        on.exit(close(con), add = TRUE)

        chunks = list()
        repeat {
            chunk = readBin(con, what = "raw", n = 1024L * 1024L)
            if(!length(chunk)) break
            chunks[[length(chunks) + 1L]] = chunk
        }
        raw = if(length(chunks)) do.call(c, chunks) else raw(0)

        # R's ASCII serialization starts with "A\n" and, when stdout is a text
        # connection on Windows, may contain CRLF. Carriage returns are not part of
        # the ASCII serialization itself, so removing them restores the payload.
        if(length(raw) >= 2L && raw[1L] == as.raw(0x41) &&
            (raw[2L] == as.raw(0x0a) || raw[2L] == as.raw(0x0d))) {
            raw = raw[raw != as.raw(0x0d)]
        }

        unserialize(raw)
    } else {
        con = file("stdin", encoding = encoding)
        on.exit(close(con), add = TRUE)
        x = readLines(con, warn = FALSE)
    }
}

# first PowerShell executable available on Windows, or NULL
powershell_bin = function() {
    for(cmd in c("powershell.exe", "powershell", "pwsh.exe", "pwsh")) {
        path = Sys.which(cmd)
        if(nzchar(path)) return(path)
    }
    NULL
}
