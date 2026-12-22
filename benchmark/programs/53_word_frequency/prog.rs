use std::collections::HashMap;

fn main() {
    let words: i64 = 200_000;
    let draws = 3_000_000;
    let mut vocab: Vec<String> = Vec::new();
    for i in 0..words {
        vocab.push(format!("word{}", i));
    }
    let mut m: HashMap<&str, i32> = HashMap::new();
    let mut x: i64 = 1;
    for _ in 0..draws {
        x = (x * 48271) % 2147483647;
        let a = x % words;
        x = (x * 48271) % 2147483647;
        let b = x % words;
        *m.entry(vocab[a.min(b) as usize].as_str()).or_insert(0) += 1;
    }
    let (mut best, mut squares) = (0i64, 0i64);
    for &v in m.values() {
        let c = v as i64;
        best = best.max(c);
        squares += c * c;
    }
    println!("{}\n{}\n{}", m.len(), best, squares);
}
