
rscript_bin = function() {
    bin = R.home("bin")
    guess = c(file.path(bin, "Rscript"),
              file.path(bin, "Rscript.exe"),
              file.path(bin, "x64", "Rscript.exe"),
              file.path(bin, "x64", "Rscript"))
    for(p in guess) {
        if(file.exists(p)) return(p)
    }
    file.path(bin, "Rscript")
}
