use std::collections::HashMap;

fn main() {
    let n: i32 = 2_000_000;
    let mut m: HashMap<i32, i32> = HashMap::new();
    for i in 0..n {
        m.insert(i, i * 3);
    }
    println!("put: {}", m.len());

    let mut sum: i32 = 0;
    for i in 0..n {
        sum = sum.wrapping_add(m.get(&i).copied().unwrap_or(0));
    }
    println!("get_hit: {}", sum);

    let mut miss: i32 = 0;
    for i in 0..n {
        miss = miss.wrapping_add(m.get(&(i + n)).copied().unwrap_or(0));
    }
    println!("get_miss: {}", miss);

    let mut hc = 0;
    for i in 0..n {
        if m.contains_key(&i) {
            hc += 1;
        }
    }
    println!("has: {}", hc);

    let mut upd: HashMap<i32, i32> = HashMap::new();
    for i in 0..n {
        upd.insert(i, i);
    }
    for i in 0..n {
        upd.insert(i, i + 1);
    }
    println!("update: {} {}", upd.len(), upd[&10]);

    let mut rm: HashMap<i32, i32> = HashMap::new();
    for i in 0..n {
        rm.insert(i, i);
    }
    for i in 0..n {
        if i % 2 == 0 {
            rm.remove(&i);
        }
    }
    println!("remove: {}", rm.len());

    let mut itc: i32 = 0;
    for &v in m.values() {
        itc = itc.wrapping_add(v);
    }
    println!("iter: {}", itc);
}
