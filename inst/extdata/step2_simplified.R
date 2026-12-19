library(argitect)

argitect("input=s", "Input file.")

if(input == "-") {
    df = read_stdin()
}
print(df)