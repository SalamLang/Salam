use std::io::Write;

fn main() {
    let out = std::io::stdout();
    let mut w = std::io::BufWriter::new(out.lock());
    for i in 0..1000000 {
        write!(w, "x=").unwrap();
        write!(w, "{}", i).unwrap();
        write!(w, "; ").unwrap();
    }
    writeln!(w).unwrap();
}
