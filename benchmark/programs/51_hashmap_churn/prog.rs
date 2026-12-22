use std::collections::HashMap;

fn key_at(i: i32) -> i32 {
    ((i as i64 * 48271) % 2147483647) as i32
}

fn main() {
    let n: i32 = 1_000_000;
    let mut m: HashMap<i32, i32> = HashMap::new();
    for i in 1..=n {
        m.insert(key_at(i), i % 1000);
    }
    let mut sum = 0i64;
    let mut next = n + 1;
    for _ in 0..3 {
        for i in 1..=n {
            if let Some(v) = m.get_mut(&key_at(i)) {
                *v += 1;
            }
        }
        for i in (2..=n).step_by(2) {
            m.remove(&key_at(i));
        }
        for i in (2..=n).step_by(2) {
            m.insert(key_at(i), i % 1000);
        }
        for _ in 0..n / 4 {
            m.insert(key_at(next), 1);
            m.remove(&key_at(next - n / 4));
            next += 1;
        }
        for &v in m.values() {
            sum += v as i64;
        }
    }
    println!("{}\n{}", m.len(), sum);
}
