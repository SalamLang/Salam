use std::collections::HashMap;

fn main() {
    let n: i32 = 300_000;
    let mut keys: Vec<String> = Vec::new();
    let mut miss: Vec<String> = Vec::new();
    for i in 0..n {
        keys.push(format!("key_{}", i));
        miss.push(format!("miss_{}", i));
    }

    let mut m: HashMap<&str, i32> = HashMap::new();
    for (i, k) in keys.iter().enumerate() {
        m.insert(k, i as i32);
    }
    println!("put: {}", m.len());

    let mut sum: i32 = 0;
    for k in keys.iter() {
        sum = sum.wrapping_add(m.get(k.as_str()).copied().unwrap_or(0));
    }
    println!("get: {}", sum);

    let mut mc: i32 = 0;
    for k in miss.iter() {
        mc = mc.wrapping_add(m.get(k.as_str()).copied().unwrap_or(0));
    }
    println!("miss: {}", mc);

    let mut hc = 0;
    for k in keys.iter() {
        if m.contains_key(k.as_str()) {
            hc += 1;
        }
    }
    println!("has: {}", hc);
}
