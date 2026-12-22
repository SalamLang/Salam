package main

import (
	"fmt"
	"strconv"
)

func main() {
	n := 300000
	m := map[string]int32{}
	for i := 0; i < n; i++ {
		m["key_"+strconv.Itoa(i)] = int32(i)
	}
	fmt.Println("put:", len(m))

	var sum int32
	for i := 0; i < n; i++ {
		sum += m["key_"+strconv.Itoa(i)]
	}
	fmt.Println("get:", sum)

	var mc int32
	for i := 0; i < n; i++ {
		mc += m["miss_"+strconv.Itoa(i)]
	}
	fmt.Println("miss:", mc)

	hc := 0
	for i := 0; i < n; i++ {
		if _, ok := m["key_"+strconv.Itoa(i)]; ok {
			hc++
		}
	}
	fmt.Println("has:", hc)
}
