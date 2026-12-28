"""Serial paired Torch-N closeout benchmark. No staged files are modified."""
import argparse
import csv
import math
import os
from pathlib import Path
import statistics
import subprocess
import sys

LUA = r'''
local torch = require "torch"
local nn = require "nn"
local optim = require "optim"
local ad = require "autograd"
local mode = assert(os.getenv("TORCH_N_OPERATIONS"))
assert(ad.operations == mode)
assert(torch.backend() == "accelerate", "Accelerate required")

-- Deterministic synthetic mini-batch and parameter initialization.
local x, target = torch.DoubleTensor(32, 32), torch.LongTensor(32)
for i=1,32 do
    target[i] = (i-1)%10+1
    for j=1,32 do x[i][j] = ((i*7+j*3)%23-11)/11 end
end
local function train()
    local model = nn.Sequential():add(nn.Linear(32, 16)):add(nn.ReLU()):add(nn.Linear(16, 10))
    local params = model:parameters()
    for k,p in ipairs(params) do
        local flat = p.data:view(p.data:nElement())
        for i=1,flat:nElement() do flat[i] = ((i*7+k*3)%29-14)/100 end
    end
    local optimizer = optim.Adam(params, {lr=.002})
    local criterion = nn.CrossEntropyLoss()
    local loss
    for i=1,10 do
        optimizer:zeroGrad()
        loss = criterion:forward(model:forward(ad.constant(x)), target)
        loss:backward()
        optimizer:step()
    end
    local signature = loss.data[1][1]
    for k,p in ipairs(params) do signature = signature + k*p.data:sum() end
    return signature
end

-- Representative matmul and shared view ownership workloads from ownership_bench.lua.
local a, b = torch.DoubleTensor(64,64), torch.DoubleTensor(64,64)
for i=1,64 do
    for j=1,64 do
        a[i][j] = ((i*3+j*5)%17-8)/8
        b[i][j] = ((i*7+j*2)%19-9)/8
    end
end
local na, nb = torch.nativeTensor(a), torch.nativeTensor(b)
local function matmul()
    local sum = 0
    for i=1,2000 do
        if mode == "sol" then sum = sum + na:matmul(nb):sum()
        else sum = sum + torch.mm(a,b):sum() end
    end
    return sum
end
local function view()
    local sum = 0
    for i=1,20000 do
        if mode == "sol" then sum = sum + na:narrow(1,3,4):nElement()
        else sum = sum + a:narrow(1,3,4):nElement() end
    end
    return sum
end
for _,case in ipairs{{"mlp_train",train},{"matmul_64",matmul},{"shared_narrow",view}} do
    collectgarbage("collect")
    local start = os.clock()
    local signature = case[2]()
    local elapsed = os.clock()-start
    io.write(string.format("PAIR\t%s\t%.9g\t%.17g\n",case[1],elapsed,signature))
end
'''

CASES = {"mlp_train", "matmul_64", "shared_narrow"}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--runtime", action="append", required=True,
                        help="NAME=path/to/staged/thlua (repeat for each runtime)")
    parser.add_argument("--output", type=Path, required=True, help="Raw sample CSV")
    args = parser.parse_args()
    runtimes = []
    for spec in args.runtime:
        name, path = spec.split("=", 1)
        exe = Path(path).resolve()
        if not exe.is_file() or any(n == name for n, _ in runtimes):
            parser.error(f"Invalid or duplicate runtime {spec}")
        runtimes.append((name, exe))
    env = os.environ.copy()
    env.update(TORCH_N_BACKEND="accelerate", OMP_NUM_THREADS="1",
               OPENBLAS_NUM_THREADS="1", VECLIB_MAXIMUM_THREADS="1")
    for key in ("TORCH_N_GRAPH", "TORCH_N_JIT", "TORCH_N_FUSED_ADAM"):
        env.pop(key, None)
    samples = []
    signatures = {}
    # One untimed process per pairing warms caches; alternate order each round.
    pairs = [(name, exe, mode) for name, exe in runtimes for mode in ("legacy", "sol")]
    for round_index in range(-1, 5):
        order = pairs if round_index % 2 == 0 else list(reversed(pairs))
        for name, exe, mode in order:
            child_env = dict(env, TORCH_N_OPERATIONS=mode)
            result = subprocess.run([str(exe), "/dev/stdin"], input=LUA, text=True,
                                    cwd=exe.parent, env=child_env, capture_output=True)
            if result.returncode:
                raise RuntimeError(f"{name}/{mode}: {result.stderr}\n{result.stdout}")
            found = set()
            for line in result.stdout.splitlines():
                if not line.startswith("PAIR\t"):
                    continue
                _, case, seconds, sig = line.split("\t")
                seconds, sig = float(seconds), float(sig)
                if case not in CASES or case in found or not math.isfinite(sig) or seconds <= 0:
                    raise RuntimeError(f"Invalid result: {line}")
                found.add(case)
                if case in signatures and not math.isclose(sig, signatures[case], rel_tol=1e-9, abs_tol=1e-9):
                    raise RuntimeError(f"{case} signature mismatch: {sig} vs {signatures[case]}")
                signatures.setdefault(case, sig)
                if round_index >= 0:
                    samples.append((name, mode, case, round_index+1, seconds, sig))
            if found != CASES:
                raise RuntimeError(f"Incomplete output from {name}/{mode}: {result.stdout}")
    with args.output.open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(("runtime", "mode", "workload", "round", "cpu_seconds", "signature"))
        writer.writerows(samples)
    print("runtime,workload,legacy_median_s,sol_median_s,legacy_over_sol")
    for name, _ in runtimes:
        for case in sorted(CASES):
            medians = [statistics.median(row[4] for row in samples
                       if row[:3] == (name, mode, case)) for mode in ("legacy", "sol")]
            print(f"{name},{case},{medians[0]:.9g},{medians[1]:.9g},{medians[0]/medians[1]:.4f}")


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, RuntimeError) as error:
        sys.exit(str(error))
