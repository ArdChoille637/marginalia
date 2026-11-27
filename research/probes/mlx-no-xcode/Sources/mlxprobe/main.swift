import Foundation
import MLX

print("default device:", Device.defaultDevice())
let n = 2048
let a = MLXRandom.normal([n, n])
let b = MLXRandom.normal([n, n])
var c = matmul(a, b); eval(c)          // warm-up (loads kernels)
let t0 = Date()
for _ in 0..<10 { c = matmul(a, b); eval(c) }
let dt = Date().timeIntervalSince(t0)
print(String(format: "10x %dx%d matmul: %.3f s  (%.1f GFLOP/s)", n, n, dt, 10 * 2 * pow(Double(n), 3) / dt / 1e9))
let s = (a * 2 + 1).sum(); eval(s)
print("sum check:", s.item(Float.self))
