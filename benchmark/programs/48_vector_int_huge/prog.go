package main

import "fmt"

func main() {
	n := 5000000
	var pushed, popped, final int64
	for r := 0; r < 4; r++ {
		var v []int32
		for i := 0; i < n; i++ {
			v = append(v, int32((int64(i+r)*48271)%1000003))
		}
		for _, x := range v {
			pushed += int64(x)
		}
		for i := range v {
			v[i] = (v[i]*3 + 1) % 1000003
		}
		for i := 0; i < n/2; i++ {
			popped += int64(v[len(v)-1])
			v = v[:len(v)-1]
		}
		for i := 0; i < n/2; i++ {
			v = append(v, int32(i%1000))
		}
		for _, x := range v {
			final += int64(x)
		}
	}
	fmt.Printf("%d\n%d\n%d\n", pushed, popped, final)
}
