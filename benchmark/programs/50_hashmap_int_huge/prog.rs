use std::collections::HashMap;

fn key_at(i: i32) -> i32 {
    ((i as i64 * 48271) % 2147483647) as i32
}

fn main() {
    let n: i32 = 2_000_000;
    let mut m: HashMap<i32, i32> = HashMap::new();
    for i in 1..=n {
        m.insert(key_at(i), i);
    }
    let (mut sum, mut hits) = (0i64, 0i64);
    for _ in 0..2 {
        for i in 1..=n {
            if let Some(&v) = m.get(&key_at(i)) {
                sum += v as i64;
            }
        }
        for i in 1..=2 * n {
            if m.contains_key(&key_at(i)) {
                hits += 1;
            }
        }
    }
    println!("{}\n{}\n{}", m.len(), sum, hits);
}
