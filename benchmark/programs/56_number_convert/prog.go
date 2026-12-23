package main

import (
	"fmt"
	"strconv"
)

func main() {
	var isum int64
	var fsum float64
	for i := int64(0); i < 1000000; i++ {
		a := strconv.FormatInt(i*7919-500000, 10)
		n, _ := strconv.ParseInt(a, 10, 64)
		isum += n
		b := strconv.FormatFloat(float64(i)/64.0, 'g', -1, 64)
		d, _ := strconv.ParseFloat(b, 64)
		fsum += d
	}
	fmt.Printf("%d\n%.2f\n", isum, fsum)
}
