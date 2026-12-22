use std::collections::HashMap;

fn main() {
    let n: i64 = 1_000_000;
    let mut keys: Vec<String> = Vec::new();
    let mut miss: Vec<String> = Vec::new();
    for i in 0..n {
        let x = ((i + 1) * 48271) % 2147483647;
        keys.push(format!("key_{}", x));
        miss.push(format!("miss_{}", x));
    }
    let mut m: HashMap<&str, i32> = HashMap::new();
    for (i, k) in keys.iter().enumerate() {
        m.insert(k, i as i32);
    }
    let (mut sum, mut hits) = (0i64, 0i64);
    for _ in 0..2 {
        for k in keys.iter() {
            if let Some(&v) = m.get(k.as_str()) {
                sum += v as i64;
            }
        }
        for k in miss.iter() {
            if m.contains_key(k.as_str()) {
                hits += 1;
            }
        }
    }
    println!("{}\n{}\n{}", m.len(), sum, hits);
}
