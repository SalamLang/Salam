package main

import "fmt"

func main() {
	n := int32(2000000)
	m := map[int32]int32{}
	for i := int32(0); i < n; i++ {
		m[i] = i * 3
	}
	fmt.Println("put:", len(m))

	var sum int32
	for i := int32(0); i < n; i++ {
		sum += m[i]
	}
	fmt.Println("get_hit:", sum)

	var miss int32
	for i := int32(0); i < n; i++ {
		miss += m[i+n]
	}
	fmt.Println("get_miss:", miss)

	hc := 0
	for i := int32(0); i < n; i++ {
		if _, ok := m[i]; ok {
			hc++
		}
	}
	fmt.Println("has:", hc)

	upd := map[int32]int32{}
	for i := int32(0); i < n; i++ {
		upd[i] = i
	}
	for i := int32(0); i < n; i++ {
		upd[i] = i + 1
	}
	fmt.Println("update:", len(upd), upd[10])

	rm := map[int32]int32{}
	for i := int32(0); i < n; i++ {
		rm[i] = i
	}
	for i := int32(0); i < n; i++ {
		if i%2 == 0 {
			delete(rm, i)
		}
	}
	fmt.Println("remove:", len(rm))

	var itc int32
	for _, v := range m {
		itc += v
	}
	fmt.Println("iter:", itc)
}
