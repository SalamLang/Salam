package main

import (
	"bufio"
	"os"
	"strconv"
)

func main() {
	w := bufio.NewWriter(os.Stdout)
	defer w.Flush()
	for i := 0; i < 1000000; i++ {
		w.WriteString("x=")
		w.WriteString(strconv.Itoa(i))
		w.WriteString("; ")
	}
	w.WriteString("\n")
}
