package main

import "fmt"

const S = 64
const P = S * S

func conv(in []float32, ic int, w []float32, oc int, k int, group int) []float32 {
	out := make([]float32, oc*P)
	cg := ic / group
	og := oc / group
	pad := k / 2
	for o := 0; o < oc; o++ {
		for i := 0; i < cg; i++ {
			src := in[((o/og)*cg+i)*P:]
			for r := 0; r < k; r++ {
				for q := 0; q < k; q++ {
					v := w[((o*cg+i)*k+r)*k+q]
					lo := max(pad-q, 0)
					hi := S - max(q-pad, 0)
					for y := max(pad-r, 0); y < S-max(r-pad, 0); y++ {
						s := src[(y+r-pad)*S+lo+q-pad:]
						d := out[(o*S+y)*S+lo : (o*S+y)*S+hi]
						for z := range d {
							d[z] += v * s[z]
						}
					}
				}
			}
		}
	}
	for i := range out {
		if out[i] < 0 {
			out[i] = 0
		}
	}
	return out
}

func main() {
	x := make([]float32, 3*P)
	w1 := make([]float32, 16*3*9)
	w2 := make([]float32, 16*9)
	w3 := make([]float32, 32*16)
	for i := range w1 {
		w1[i] = float32((i*5+2)%7 - 3)
	}
	for i := range w2 {
		w2[i] = float32((i*3+1)%5 - 2)
	}
	for i := range w3 {
		w3[i] = float32((i*11+4)%7 - 3)
	}
	var checksum int64 = 0
	for round := 0; round < 20; round++ {
		for i := range x {
			x[i] = float32((i*7 + 3 + round) % 5)
		}
		a := conv(x, 3, w1, 16, 3, 1)
		b := conv(a, 16, w2, 16, 3, 16)
		c := conv(b, 16, w3, 32, 1, 1)
		for o := 0; o < 32; o++ {
			for y := 0; y < S; y += 2 {
				for z := 0; z < S; z += 2 {
					p := (o*S+y)*S + z
					m := max(c[p], c[p+1], c[p+S], c[p+S+1])
					checksum = (checksum + int64(m)) % 1000000007
				}
			}
		}
	}
	fmt.Println(checksum)
}
