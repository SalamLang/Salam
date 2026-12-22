package main

import (
	"fmt"
	"strconv"
)

func main() {
	words := int64(200000)
	draws := 3000000
	var vocab []string
	for i := int64(0); i < words; i++ {
		vocab = append(vocab, "word"+strconv.FormatInt(i, 10))
	}
	m := map[string]int32{}
	x := int64(1)
	for i := 0; i < draws; i++ {
		x = (x * 48271) % 2147483647
		a := x % words
		x = (x * 48271) % 2147483647
		b := x % words
		m[vocab[min(a, b)]]++
	}
	var best, squares int64
	for _, v := range m {
		c := int64(v)
		best = max(best, c)
		squares += c * c
	}
	fmt.Printf("%d\n%d\n%d\n", len(m), best, squares)
}
