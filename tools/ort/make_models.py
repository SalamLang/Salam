import sys
import numpy as np
import onnx
from onnx import TensorProto as T, helper as h, numpy_helper as nh

out = sys.argv[1]
rng = np.random.RandomState(7)


def save(name, nodes, inputs, outputs, inits=()):
    g = h.make_graph(nodes, name, inputs, outputs, list(inits))
    m = h.make_model(g, opset_imports=[h.make_opsetid("", 13)], ir_version=8)
    onnx.checker.check_model(m)
    onnx.save(m, f"{out}/{name}.onnx")


def vi(name, t, shape):
    return h.make_tensor_value_info(name, t, shape)


save("add_f32", [h.make_node("Add", ["a", "b"], ["y"])],
     [vi("a", T.FLOAT, [2, 3]), vi("b", T.FLOAT, [2, 3])], [vi("y", T.FLOAT, [2, 3])])
save("add_i64", [h.make_node("Add", ["a", "b"], ["y"])],
     [vi("a", T.INT64, [4]), vi("b", T.INT64, [4])], [vi("y", T.INT64, [4])])
save("u8_norm", [h.make_node("Cast", ["x"], ["f"], to=T.FLOAT), h.make_node("Div", ["f", "k"], ["y"])],
     [vi("x", T.UINT8, [1, 2, 2])], [vi("y", T.FLOAT, [1, 2, 2])],
     [nh.from_array(np.array(255.0, dtype=np.float32), "k")])
save("u8_id", [h.make_node("Identity", ["x"], ["y"])],
     [vi("x", T.UINT8, [2, 3])], [vi("y", T.UINT8, [2, 3])])
save("matmul", [h.make_node("MatMul", ["a", "b"], ["y"])],
     [vi("a", T.FLOAT, [2, 3]), vi("b", T.FLOAT, [3, 2])], [vi("y", T.FLOAT, [2, 2])])
w = rng.randn(2, 1, 3, 3).astype(np.float32)
bias = rng.randn(2).astype(np.float32)
save("conv", [h.make_node("Conv", ["x", "w", "b"], ["y"], pads=[1, 1, 1, 1])],
     [vi("x", T.FLOAT, [1, 1, 5, 5])], [vi("y", T.FLOAT, [1, 2, 5, 5])],
     [nh.from_array(w, "w"), nh.from_array(bias, "b")])
cw = rng.randn(4, 1, 3, 3).astype(np.float32) * 0.5
cb = rng.randn(4).astype(np.float32) * 0.1
fw = rng.randn(4 * 3 * 3, 10).astype(np.float32) * 0.3
fb = rng.randn(10).astype(np.float32) * 0.1
shape = np.array([1, -1], dtype=np.int64)
save("mnist",
     [h.make_node("Conv", ["x", "cw", "cb"], ["c"], pads=[0, 0, 0, 0]),
      h.make_node("Relu", ["c"], ["r"]),
      h.make_node("MaxPool", ["r"], ["p"], kernel_shape=[2, 2], strides=[2, 2]),
      h.make_node("Reshape", ["p", "shp"], ["f"]),
      h.make_node("MatMul", ["f", "fw"], ["m"]),
      h.make_node("Add", ["m", "fb"], ["z"]),
      h.make_node("Softmax", ["z"], ["y"], axis=1)],
     [vi("x", T.FLOAT, [1, 1, 8, 8])], [vi("y", T.FLOAT, [1, 10])],
     [nh.from_array(cw, "cw"), nh.from_array(cb, "cb"), nh.from_array(fw, "fw"),
      nh.from_array(fb, "fb"), nh.from_array(shape, "shp")])
