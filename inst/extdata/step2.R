library(argitect)
argitect("input=s", "Data")
if(input == "-") {
    raw = readBin(file("stdin", "rb"), what = "raw", n = 1e9)
} else {
    raw = readRDS(input)
}
obj = unserialize(raw)
print(obj)