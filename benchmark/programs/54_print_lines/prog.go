package main

import (
	"bufio"
	"os"
	"strconv"
)

func main() {
	w := bufio.NewWriter(os.Stdout)
	defer w.Flush()
	for i := 0; i < 250000; i++ {
		w.WriteString("salam benchmark line\n")
		w.WriteString(strconv.Itoa(i))
		w.WriteString("\n")
		w.WriteString(strconv.FormatFloat(float64(i)+0.25, 'f', -1, 64))
		w.WriteString("\nitem ")
		w.WriteString(strconv.Itoa(i))
		w.WriteString(" of many\n")
	}
}
