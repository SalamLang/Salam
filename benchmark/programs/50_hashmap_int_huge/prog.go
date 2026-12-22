package main

import "fmt"

func keyAt(i int) int32 {
	return int32((int64(i) * 48271) % 2147483647)
}

func main() {
	n := 2000000
	m := map[int32]int32{}
	for i := 1; i <= n; i++ {
		m[keyAt(i)] = int32(i)
	}
	var sum, hits int64
	for r := 0; r < 2; r++ {
		for i := 1; i <= n; i++ {
			if v, ok := m[keyAt(i)]; ok {
				sum += int64(v)
			}
		}
		for i := 1; i <= 2*n; i++ {
			if _, ok := m[keyAt(i)]; ok {
				hits++
			}
		}
	}
	fmt.Printf("%d\n%d\n%d\n", len(m), sum, hits)
}
