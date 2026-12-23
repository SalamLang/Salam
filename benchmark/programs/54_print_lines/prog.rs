use std::io::Write;

fn main() {
    let out = std::io::stdout();
    let mut w = std::io::BufWriter::new(out.lock());
    for i in 0..250000 {
        writeln!(w, "salam benchmark line").unwrap();
        writeln!(w, "{}", i).unwrap();
        writeln!(w, "{}", i as f64 + 0.25).unwrap();
        writeln!(w, "item {} of {}", i, "many").unwrap();
    }
}
