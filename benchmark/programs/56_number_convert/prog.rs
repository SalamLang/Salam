fn main() {
    let mut isum: i64 = 0;
    let mut fsum: f64 = 0.0;
    for i in 0..1000000i64 {
        let a = (i * 7919 - 500000).to_string();
        isum += a.parse::<i64>().unwrap();
        let b = (i as f64 / 64.0).to_string();
        fsum += b.parse::<f64>().unwrap();
    }
    println!("{}\n{:.2}", isum, fsum);
}
