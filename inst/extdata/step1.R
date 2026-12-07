library(argitect)
argitect("output=s", "Data")
raw = serialize(iris[1:4, ], connection = NULL)
if(output == "-") {
    writeBin(raw, pipe("cat", "wb")) # or writeBin(raw, file("/dev/stdout", "wb"))
} else {
    saveRDS(raw, output)
}
