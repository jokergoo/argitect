library(argitect)

argitect("output=s", "Output file.")

if(output == "-") {
    write_stdout(iris[1:4, ])
}