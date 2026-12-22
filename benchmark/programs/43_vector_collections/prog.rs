fn main() {
    let n: i32 = 5_000_000;
    let mut v: Vec<i32> = Vec::new();
    for i in 0..n {
        v.push(i);
    }
    println!("push: {}", v.len());

    let mut sum: i32 = 0;
    for i in 0..n as usize {
        sum = sum.wrapping_add(v[i]);
    }
    println!("get: {}", sum);

    let mut s2: i32 = 0;
    for &x in v.iter() {
        s2 = s2.wrapping_add(x);
    }
    println!("iter: {}", s2);

    let w = v.clone();
    println!("clone: {}", w.len());

    let mut e: Vec<i32> = Vec::new();
    e.extend_from_slice(&v);
    println!("extend: {}", e.len());

    let sl = v[1000..101000].to_vec();
    println!("slice: {}", sl.len());

    let mut m: Vec<i32> = Vec::new();
    for i in 0..200_000 {
        m.insert(m.len(), i);
    }
    println!("insert_end: {}", m.len());

    let mut r: Vec<i32> = Vec::new();
    for i in 0..20000 {
        r.push(i);
    }
    for _ in 0..5000 {
        r.remove(0);
    }
    println!("remove_front: {}", r.len());
}
