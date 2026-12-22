package main

import (
	"fmt"
	"strconv"
)

func main() {
	n := 300000
	var keys, miss []string
	for i := 0; i < n; i++ {
		keys = append(keys, "key_"+strconv.Itoa(i))
		miss = append(miss, "miss_"+strconv.Itoa(i))
	}

	m := map[string]int32{}
	for i := 0; i < n; i++ {
		m[keys[i]] = int32(i)
	}
	fmt.Println("put:", len(m))

	var sum int32
	for i := 0; i < n; i++ {
		sum += m[keys[i]]
	}
	fmt.Println("get:", sum)

	var mc int32
	for i := 0; i < n; i++ {
		mc += m[miss[i]]
	}
	fmt.Println("miss:", mc)

	hc := 0
	for i := 0; i < n; i++ {
		if _, ok := m[keys[i]]; ok {
			hc++
		}
	}
	fmt.Println("has:", hc)
}
