fn main() {
    let n: usize = 5_000_000;
    let mut a = vec![0i32; n];
    for i in 0..n {
        a[i] = ((i as i64 * 48271) % 1_000_003) as i32;
    }
    let (mut seq, mut strided, mut scattered) = (0i64, 0i64, 0i64);
    for _ in 0..4 {
        for &x in a.iter() {
            seq += x as i64;
        }
        for s in 0..16 {
            let mut i = s;
            while i < n {
                strided += a[i] as i64;
                i += 16;
            }
        }
        for i in 0..n {
            scattered += a[(((i as i64 + 1) * 48271) % n as i64) as usize] as i64;
        }
        for i in 0..n / 2 {
            a[i] = (a[i] + a[n - 1 - i]) % 1_000_003;
        }
    }
    println!("{}\n{}\n{}", seq, strided, scattered);
}
