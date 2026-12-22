import os
import subprocess
import sys

import numpy as np
import onnxruntime as ort

salam, std, models = sys.argv[1], sys.argv[2], sys.argv[3]
lib = sys.argv[4]
provider = sys.argv[5] if len(sys.argv) > 5 else "cpu"
names = ["add_f32", "add_i64", "u8_norm", "u8_id", "matmul", "conv", "mnist"]
worst = 0.0


def fill(shape, dtype):
    n = int(np.prod(shape))
    i = np.arange(n, dtype=np.int64)
    if np.issubdtype(dtype, np.floating):
        return ((((i * 7) + 3) % 17) / 8.0 - 1.0).astype(dtype).reshape(shape)
    return (((i * 37) + 11) % 256).astype(dtype).reshape(shape)


for name in names:
    sess = ort.InferenceSession(f"{models}/{name}.onnx", providers=["CPUExecutionProvider"])
    feeds = {}
    for inp in sess.get_inputs():
        shape = [d if isinstance(d, int) and d > 0 else 1 for d in inp.shape]
        dt = {"tensor(float)": np.float32, "tensor(int64)": np.int64, "tensor(uint8)": np.uint8}[inp.type]
        feeds[inp.name] = fill(shape, dt)
    want = sess.run(None, feeds)
    r = subprocess.run([salam, "run", "tools/ort/live.salam", "--", f"{models}/{name}.onnx", provider],
                       capture_output=True, text=True, env={**os.environ, "SALAM_STD": std, "SALAM_ONNXRUNTIME": lib})
    lines = r.stdout.split("\n")
    got = []
    cur = None
    for ln in lines:
        p = ln.split()
        if not p:
            continue
        if p[0] == "out":
            cur = []
            got.append((int(p[1]), [int(x) for x in p[2:]], cur))
        elif p[0] == "v":
            cur.append(float(p[2]))
        else:
            print(name, "FAIL", r.stdout, r.stderr)
            sys.exit(1)
    ok = len(got) == len(want)
    md = 0.0
    for (dt, dims, vals), w in zip(got, want):
        ok = ok and dims == list(w.shape) and len(vals) == w.size
        if ok:
            md = max(md, float(np.max(np.abs(np.array(vals) - w.astype(np.float64).ravel()))))
    worst = max(worst, md)
    print(f"{name}: outputs={len(got)} shapes_match={ok} max_abs_diff={md:.3e} first={got[0][2][:4] if got else None} want={want[0].ravel()[:4].tolist()}")
    if not ok or md > 1e-5:
        sys.exit(1)
print("python onnxruntime", ort.__version__, "worst max_abs_diff", f"{worst:.3e}")
