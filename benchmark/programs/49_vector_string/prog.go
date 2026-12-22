package main

import (
	"fmt"
	"strconv"
	"strings"
)

func main() {
	n := 1000000
	var v []string
	for i := 0; i < n; i++ {
		v = append(v, "item_"+strconv.FormatInt((int64(i+1)*48271)%2147483647, 10))
	}
	var total, ends, has, rising int64
	for p := 0; p < 5; p++ {
		for i := 0; i < len(v); i++ {
			total += int64(len(v[i]))
			if v[i][len(v[i])-1] == '7' {
				ends++
			}
			if strings.Contains(v[i], "99") {
				has++
			}
			if i > 0 && v[i-1] < v[i] {
				rising++
			}
		}
	}
	fmt.Printf("%d\n%d\n%d\n%d\n", total, ends, has, rising)
}
