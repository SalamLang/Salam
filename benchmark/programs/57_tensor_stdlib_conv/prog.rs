const S: usize = 64;
const P: usize = S * S;

fn conv(input: &[f32], ic: usize, w: &[f32], oc: usize, k: usize, group: usize) -> Vec<f32> {
    let mut out = vec![0f32; oc * P];
    let cg = ic / group;
    let og = oc / group;
    let pad = k / 2;
    for o in 0..oc {
        for i in 0..cg {
            let src = &input[((o / og) * cg + i) * P..];
            for r in 0..k {
                for q in 0..k {
                    let v = w[((o * cg + i) * k + r) * k + q];
                    let lo = pad.saturating_sub(q);
                    let hi = S - q.saturating_sub(pad);
                    for y in pad.saturating_sub(r)..S - r.saturating_sub(pad) {
                        let s = &src[(y + r - pad) * S + lo + q - pad..];
                        let d = &mut out[(o * S + y) * S + lo..(o * S + y) * S + hi];
                        for (a, b) in d.iter_mut().zip(s) {
                            *a += v * b;
                        }
                    }
                }
            }
        }
    }
    for v in out.iter_mut() {
        *v = v.max(0.0);
    }
    out
}

fn main() {
    let w1: Vec<f32> = (0..16 * 3 * 9).map(|i| ((i * 5 + 2) % 7 - 3) as f32).collect();
    let w2: Vec<f32> = (0..16 * 9).map(|i| ((i * 3 + 1) % 5 - 2) as f32).collect();
    let w3: Vec<f32> = (0..32 * 16).map(|i| ((i * 11 + 4) % 7 - 3) as f32).collect();
    let mut checksum: i64 = 0;
    for round in 0..20 {
        let x: Vec<f32> = (0..3 * P).map(|i| ((i * 7 + 3 + round) % 5) as f32).collect();
        let a = conv(&x, 3, &w1, 16, 3, 1);
        let b = conv(&a, 16, &w2, 16, 3, 16);
        let c = conv(&b, 16, &w3, 32, 1, 1);
        for o in 0..32 {
            for y in (0..S).step_by(2) {
                for z in (0..S).step_by(2) {
                    let p = (o * S + y) * S + z;
                    let m = c[p].max(c[p + 1]).max(c[p + S]).max(c[p + S + 1]);
                    checksum = (checksum + m as i64) % 1000000007;
                }
            }
        }
    }
    println!("{}", checksum);
}
