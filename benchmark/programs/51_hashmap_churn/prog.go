package main

import "fmt"

func keyAt(i int) int32 {
	return int32((int64(i) * 48271) % 2147483647)
}

func main() {
	n := 1000000
	m := map[int32]int32{}
	for i := 1; i <= n; i++ {
		m[keyAt(i)] = int32(i % 1000)
	}
	var sum int64
	next := n + 1
	for r := 0; r < 3; r++ {
		for i := 1; i <= n; i++ {
			k := keyAt(i)
			if v, ok := m[k]; ok {
				m[k] = v + 1
			}
		}
		for i := 2; i <= n; i += 2 {
			delete(m, keyAt(i))
		}
		for i := 2; i <= n; i += 2 {
			m[keyAt(i)] = int32(i % 1000)
		}
		for i := 0; i < n/4; i++ {
			m[keyAt(next)] = 1
			delete(m, keyAt(next-n/4))
			next++
		}
		for _, v := range m {
			sum += int64(v)
		}
	}
	fmt.Printf("%d\n%d\n", len(m), sum)
}
