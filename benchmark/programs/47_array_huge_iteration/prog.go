package main

import "fmt"

func main() {
	n := 5000000
	a := make([]int32, n)
	for i := 0; i < n; i++ {
		a[i] = int32((int64(i) * 48271) % 1000003)
	}
	var seq, strided, scattered int64
	for p := 0; p < 4; p++ {
		for _, x := range a {
			seq += int64(x)
		}
		for s := 0; s < 16; s++ {
			for i := s; i < n; i += 16 {
				strided += int64(a[i])
			}
		}
		for i := 0; i < n; i++ {
			scattered += int64(a[((int64(i)+1)*48271)%int64(n)])
		}
		for i := 0; i < n/2; i++ {
			a[i] = (a[i] + a[n-1-i]) % 1000003
		}
	}
	fmt.Printf("%d\n%d\n%d\n", seq, strided, scattered)
}
