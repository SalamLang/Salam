import numpy as np

S = 64


def windows(x, k):
    pad = k // 2
    x = np.pad(x, ((0, 0), (pad, pad), (pad, pad)))
    return np.stack([x[:, r : r + S, q : q + S] for r in range(k) for q in range(k)], axis=1)


def conv(x, w, k):
    cols = windows(x, k).reshape(-1, S * S)
    return np.maximum(w.reshape(w.shape[0], -1) @ cols, 0).reshape(-1, S, S)


def depthwise(x, w, k):
    return np.maximum(np.einsum("ckyz,ck->cyz", windows(x, k), w), 0)


def weights(n, mul, add, mod, off):
    return ((np.arange(n) * mul + add) % mod - off).astype(np.float32)


w1 = weights(16 * 3 * 9, 5, 2, 7, 3).reshape(16, 27)
w2 = weights(16 * 9, 3, 1, 5, 2).reshape(16, 9)
w3 = weights(32 * 16, 11, 4, 7, 3).reshape(32, 16)
checksum = 0
for step in range(20):
    x = weights(3 * S * S, 7, 3 + step, 5, 0).reshape(3, S, S)
    c = conv(depthwise(conv(x, w1, 3), w2, 3), w3, 1)
    pooled = c.reshape(32, S // 2, 2, S // 2, 2).max(axis=(2, 4))
    checksum = (checksum + int(pooled.astype(np.int64).sum())) % 1000000007
print(checksum)
