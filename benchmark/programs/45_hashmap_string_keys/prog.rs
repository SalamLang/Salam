use std::collections::HashMap;

fn main() {
    let n: i32 = 300_000;
    let mut m: HashMap<String, i32> = HashMap::new();
    for i in 0..n {
        m.insert(format!("key_{}", i), i);
    }
    println!("put: {}", m.len());

    let mut sum: i32 = 0;
    for i in 0..n {
        sum = sum.wrapping_add(m.get(&format!("key_{}", i)).copied().unwrap_or(0));
    }
    println!("get: {}", sum);

    let mut mc: i32 = 0;
    for i in 0..n {
        mc = mc.wrapping_add(m.get(&format!("miss_{}", i)).copied().unwrap_or(0));
    }
    println!("miss: {}", mc);

    let mut hc = 0;
    for i in 0..n {
        if m.contains_key(&format!("key_{}", i)) {
            hc += 1;
        }
    }
    println!("has: {}", hc);
}
