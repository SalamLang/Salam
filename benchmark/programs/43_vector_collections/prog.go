package main

import (
	"fmt"
	"slices"
)

func main() {
	n := 5000000
	var v []int32
	for i := 0; i < n; i++ {
		v = append(v, int32(i))
	}
	fmt.Println("push:", len(v))

	var sum int32
	for i := 0; i < n; i++ {
		sum += v[i]
	}
	fmt.Println("get:", sum)

	var s2 int32
	for _, x := range v {
		s2 += x
	}
	fmt.Println("iter:", s2)

	w := slices.Clone(v)
	fmt.Println("clone:", len(w))

	var e []int32
	e = append(e, v...)
	fmt.Println("extend:", len(e))

	sl := slices.Clone(v[1000:101000])
	fmt.Println("slice:", len(sl))

	var m []int32
	for i := 0; i < 200000; i++ {
		m = slices.Insert(m, len(m), int32(i))
	}
	fmt.Println("insert_end:", len(m))

	var r []int32
	for i := 0; i < 20000; i++ {
		r = append(r, int32(i))
	}
	for i := 0; i < 5000; i++ {
		r = slices.Delete(r, 0, 1)
	}
	fmt.Println("remove_front:", len(r))
}
