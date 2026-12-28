# Torch-N migration benchmarks

## In plain language

Torch-N went from taking about **136–139 milliseconds to train on the
test workload to about 3 milliseconds**. For recognizing digits with
the trained model, it went from about **153 milliseconds to about
1.4–1.5 milliseconds**. That is roughly **45–46× faster training**
and **104–109× faster inference** from the early CPU prototype to the
optimized build.

On the same test, optimized Torch-N and PyTorch were close on training.
Torch-N had a slightly lower middle time across runs, and the timing
ranges overlapped. PyTorch was quicker at recognizing digits. The
benchmark checked that the numerical results agreed.

Most of the end-to-end gain came as Torch-N adopted Apple’s optimized CPU
math library and improved its training code. Sol-N helped by letting
Torch-N keep its data in the new bindings for longer. In a separate
same-executable test that switched only the training route, the Sol-N
route used **9–11% less CPU time for MNIST training**.
[Paired Sol-N comparison](PHASE7.md#torch-n-and-pytorch)

## Overall CPU comparison

Median time in milliseconds. Lower is better. Training covers ten Adam
updates on the same 128-image batch. Inference covers twenty passes of
128 images. The tests used Float64 and one CPU thread on an Apple M4 Max.

| Implementation | Training (ms) | Inference (ms) |
| --- | ---: | ---: |
| Early Torch-N, Torch7 scalar TH, Lua 5.5.1 | 136.093 | 153.100 |
| Early Torch-N, Torch7 scalar TH, LuaJIT | 139.120 | 153.315 |
| Optimized Torch-N, Accelerate and Sol-N, Lua 5.5.1 | 3.029 | 1.469 |
| Optimized Torch-N, Accelerate and Sol-N, LuaJIT | 3.032 | 1.412 |
| PyTorch 2.16.0 CPU reference | 3.216 | 1.289 |

- **Compared with the early CPU prototype**, Lua 5.5.1 improved by
  44.9× in training and 104.2× in inference. LuaJIT improved by 45.9×
  and 108.6×, respectively.
- **Compared with PyTorch**, optimized Torch-N's training median was
  about 6% lower on either Lua runtime. PyTorch's inference median
  was 9–12% lower than Torch-N's.

The early baseline uses Torch7's scalar TH kernels inside the original
Torch-N prototype, with seven measured samples per runtime. It represents
an earlier Torch-N build. There is no standalone stock Torch7 run in this
comparison. The optimized rows pool 14 samples per runtime and the
contemporary PyTorch reference pools 28. The early and optimized
measurements were collected in separate benchmark rounds, so the total
speedup reflects several changes across the project. [Early benchmark
report](https://github.com/WinLua/Torch-N/blob/21b8c9f1a6527acc42abbc21c18604fd7df8ba2c/RUNTIME-RESULTS.md)
· [Early raw samples](maintenance/torch-n/early-scalar-mnist.csv)
· [Optimized benchmark report](https://github.com/WinLua/Torch-N/blob/30cfb39d7eefaf48f45f534f32fb26229188fdb7/TRAINING-RESULTS.md)

## What changed during the migration

These measurements come from the committed Torch-N CPU upgrade at
[`30cfb39`](https://github.com/WinLua/Torch-N/tree/30cfb39d7eefaf48f45f534f32fb26229188fdb7).
They were collected on an Apple M4 Max using one CPU thread and Float64.
Torch-N pinned Sol-N at `d551304b` and built the C++20 bindings with XMake PCH.
The source reports have the build, parity and reproduction commands.
The [MNIST raw samples](maintenance/torch-n/mnist.csv) copy the original timing
and checksum fields from the committed JSON files for each paired experiment.

Each stage below compares two routes within one executable. The stages
measure different changes and their percentages should be read independently.

## Moving training operations to Sol-N

Selected graph operations moved to Sol-N registrations while continuing
to use the same TH kernels. With Accelerate, the same-binary legacy
and Sol-N routes produced matching checksums. [Torch-N operation report](https://github.com/WinLua/Torch-N/blob/30cfb39d7eefaf48f45f534f32fb26229188fdb7/OPERATIONS-RESULTS.md)

| Runtime | MNIST training, legacy → Sol-N (ms) | MNIST inference, legacy → Sol-N (ms) |
| --- | ---: | ---: |
| Lua 5.5.1 | 3.521 → 3.421 | 1.687 → 1.582 |
| LuaJIT | 3.657 → 3.385 | 1.599 → 1.552 |

## Keeping graph data in native owners

Both routes use Sol-N operations. The bridge converts through legacy
Torch tensors between operations. The native graph retains Sol-N
tensor owners and exports a legacy alias when public access needs one.
[Graph report](https://github.com/WinLua/Torch-N/blob/30cfb39d7eefaf48f45f534f32fb26229188fdb7/GRAPH-RESULTS.md)

Five processes per combination ran 100 Adam updates on a 64 → 96 → 10
classifier at batch size 32, after ten warmups. These are medians with
Accelerate. [Per-process samples](maintenance/torch-n/graph-profile.tsv)

| Runtime | CPU time, bridge → native (ms) | Peak RSS, bridge → native (MiB) |
| --- | ---: | ---: |
| Lua 5.5.1 | 11.286 → 9.662 (14.4% lower) | 49.38 → 37.86 (23.3% lower) |
| LuaJIT | 11.179 → 9.365 (16.2% lower) | 45.83 → 38.14 (16.8% lower) |

On both runtimes, imports fell from 2,300 to 900 and exports fell from
1,100 to 800. The loss checksum stayed the same and all runs returned to
zero live native tensor headers at teardown. Peak RSS covers the whole
process, including Lua and native buffers. LuaJIT's median forced
collection time rose from 0.807 to 1.041 ms in this probe.

| Runtime | MNIST training, bridge → native (ms) | MNIST inference, bridge → native (ms) |
| --- | ---: | ---: |
| Lua 5.5.1 Accelerate | 3.421 → 3.155 | 1.583 → 1.501 |
| LuaJIT Accelerate | 3.371 → 3.098 | 1.511 → 1.440 |
| LuaJIT scalar TH | 122.298 → 123.469 | 141.574 → 148.729 |

## Native activations, losses and optimizer gradients

The next change kept more training operations native and let CPU
optimizers borrow native gradients for synchronous updates. Both routes
below already use native graph ownership. [Training report](https://github.com/WinLua/Torch-N/blob/30cfb39d7eefaf48f45f534f32fb26229188fdb7/TRAINING-RESULTS.md)

| Runtime | Previous → native training (ms) | Previous → native inference (ms) |
| --- | ---: | ---: |
| Lua 5.5.1 Accelerate | 3.140 → 3.029 | 1.499 → 1.469 |
| LuaJIT Accelerate | 3.116 → 3.032 | 1.446 → 1.412 |
| Lua 5.5.1 scalar TH | 120.661 → 122.550 | 141.149 → 142.326 |
| LuaJIT scalar TH | 120.745 → 123.610 | 141.049 → 142.501 |
| PyTorch 2.16.0 reference | 3.216 | 1.289 |

MNIST training measures ten Adam updates on a 128-image batch. Inference
measures twenty forward passes of 128 images. Each Torch-N value pools
14 samples from two runs, and the PyTorch reference pools 28 samples.
Timing ranges overlap for Accelerate and PyTorch training. PyTorch's
inference median was lower in this test. Figures follow the rounding in
the source reports.
