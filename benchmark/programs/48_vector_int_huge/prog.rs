fn main() {
    let n: i32 = 5_000_000;
    let (mut pushed, mut popped, mut fin) = (0i64, 0i64, 0i64);
    for r in 0..4 {
        let mut v: Vec<i32> = Vec::new();
        for i in 0..n {
            v.push((((i + r) as i64 * 48271) % 1_000_003) as i32);
        }
        for &x in v.iter() {
            pushed += x as i64;
        }
        for x in v.iter_mut() {
            *x = (*x * 3 + 1) % 1_000_003;
        }
        for _ in 0..n / 2 {
            popped += v.pop().unwrap() as i64;
        }
        for i in 0..n / 2 {
            v.push(i % 1000);
        }
        for &x in v.iter() {
            fin += x as i64;
        }
    }
    println!("{}\n{}\n{}", pushed, popped, fin);
}
