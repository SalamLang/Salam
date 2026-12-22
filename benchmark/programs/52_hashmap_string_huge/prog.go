package main

import (
	"fmt"
	"strconv"
)

func main() {
	n := 1000000
	var keys, miss []string
	for i := 0; i < n; i++ {
		x := strconv.FormatInt((int64(i+1)*48271)%2147483647, 10)
		keys = append(keys, "key_"+x)
		miss = append(miss, "miss_"+x)
	}
	m := map[string]int32{}
	for i := 0; i < n; i++ {
		m[keys[i]] = int32(i)
	}
	var sum, hits int64
	for r := 0; r < 2; r++ {
		for i := 0; i < n; i++ {
			if v, ok := m[keys[i]]; ok {
				sum += int64(v)
			}
		}
		for i := 0; i < n; i++ {
			if _, ok := m[miss[i]]; ok {
				hits++
			}
		}
	}
	fmt.Printf("%d\n%d\n%d\n", len(m), sum, hits)
}
