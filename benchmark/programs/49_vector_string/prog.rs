fn main() {
    let n: i64 = 1_000_000;
    let mut v: Vec<String> = Vec::new();
    for i in 0..n {
        v.push(format!("item_{}", ((i + 1) * 48271) % 2147483647));
    }
    let (mut total, mut ends, mut has, mut rising) = (0i64, 0i64, 0i64, 0i64);
    for _ in 0..5 {
        for i in 0..v.len() {
            total += v[i].len() as i64;
            if v[i].ends_with('7') {
                ends += 1;
            }
            if v[i].contains("99") {
                has += 1;
            }
            if i > 0 && v[i - 1] < v[i] {
                rising += 1;
            }
        }
    }
    println!("{}\n{}\n{}\n{}", total, ends, has, rising);
}
