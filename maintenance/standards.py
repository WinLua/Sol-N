#!/usr/bin/env python3
"""Exercise the XMake standards matrix and time isolated release compilations."""
import argparse
import csv
import json
import os
from pathlib import Path
import shlex
import statistics
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[1]
CASES = [(vm, std) for std in (17, 20, 23, 26) for vm in ("lua55", "luajit")]


def configure(args, vm, std):
    key = f"{vm}-{std}"
    out = args.output / key
    out.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, XMAKE_CONFIGDIR=str(out / "config"))

    def xm(*command):
        subprocess.run([args.xmake, *command], check=True, env=env)

    options = [f"--lua_runtime={vm}", f"--cppstd=cxx{std}"]
    if args.prefixes:
        options.append(f"--lua_prefix={args.prefixes / vm}")
        if not args.measure_only:
            options.append(f"--catch_prefix={args.prefixes / 'catch2'}")
    if not args.measure_only:
        options.append("--regression=y")
    xm("f", "-c", "-y", "-m", "release", "-o", str(out), *options)
    if not args.measure_only:
        xm("build", "-j", str(args.jobs))
        xm("test")
        xm("run", "sol-smoke")
    xm("project", "-k", "compile_commands", str(out))
    db = json.loads((out / "compile_commands.json").read_text())
    entry, = [row for row in db if Path(row["file"]).name == "smoke.cpp"]
    cmd = entry["arguments"].copy()
    if Path(entry["directory"]).resolve() != ROOT or f"-std=c++{std}" not in cmd:
        raise RuntimeError(f"Unexpected working directory or language mode for {key}: {cmd}")
    cmd[cmd.index("-o") + 1] = str(out / "timed.o")
    return cmd


def pch_commands(args, vm, std):
    # XMake 3.1.3 omits -include-pch from compile_commands.json. Capture the
    # actual Clang commands so a textual include cannot masquerade as PCH reuse.
    out = args.output / f"{vm}-{std}" / "pch"
    out.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, XMAKE_CONFIGDIR=str(out / "config"))
    flags = [f"--lua_runtime={vm}", f"--cppstd=cxx{std}", "--pch=y"]
    if args.prefixes:
        flags.append(f"--lua_prefix={args.prefixes / vm}")
    subprocess.run([args.xmake, "f", "-c", "-y", "-m", "release", "-o", str(out), *flags],
                   check=True, env=env)
    log = subprocess.check_output([args.xmake, "build", "-rv", "sol-smoke"], env=env, text=True)
    (out / "build.log").write_text(log)
    subprocess.run([args.xmake, "run", "sol-smoke"], check=True, env=env)
    cmds = [shlex.split(line) for line in log.splitlines() if " -c " in line and " -o " in line]
    producers = [cmd for cmd in cmds if "c++-header" in cmd]
    consumers = [cmd for cmd in cmds if "-include-pch" in cmd]
    if len(producers) != 1 or len(consumers) != 1:
        raise RuntimeError(f"Expected Clang PCH creation and reuse in {out / 'build.log'}")
    create, reuse = producers[0], consumers[0]
    artifact = create[create.index("-o") + 1]
    if (reuse[reuse.index("-include-pch") + 1] != artifact or not Path(artifact).is_file()
            or any(f"-std=c++{std}" not in cmd for cmd in (create, reuse))):
        raise RuntimeError(f"Invalid PCH commands in {out / 'build.log'}")
    # Keep timed files separate from XMake-managed artifacts.
    create[create.index("-o") + 1] = str(out / "timed.pch")
    reuse[reuse.index("-include-pch") + 1] = str(out / "timed.pch")
    reuse[reuse.index("-o") + 1] = str(out / "timed.o")
    return create, reuse


def measure(cmd):
    start = time.perf_counter()
    pid = os.posix_spawnp(cmd[0], cmd, os.environ)
    _, status, usage = os.wait4(pid, 0)
    seconds = time.perf_counter() - start
    if status or not usage.ru_maxrss:
        raise RuntimeError(f"Compilation or RSS measurement failed: {cmd}")
    mib = usage.ru_maxrss / (1048576 if sys.platform == "darwin" else 1024)
    return seconds, mib


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--xmake", default="xmake")
    parser.add_argument("--prefixes", type=Path, help="Directory containing lua55, luajit and catch2 prefixes")
    parser.add_argument("--baseline-include", type=Path, help="Also measure a second Sol include tree")
    parser.add_argument("--jobs", type=int, default=4)
    parser.add_argument("--measure-only", action="store_true", help="Skip the regression builds and tests")
    parser.add_argument("--pch", action="store_true", help="Also time Clang PCH generation and reuse")
    parser.add_argument("--samples", type=int, default=3)
    args = parser.parse_args()
    if sys.platform not in ("darwin", "linux") or args.samples < 1 or args.jobs < 1:
        parser.error("Requires macOS or Linux and positive sample and job counts")
    args.output = args.output.resolve()
    if args.prefixes:
        args.prefixes = args.prefixes.resolve()
    if args.baseline_include:
        args.baseline_include = args.baseline_include.resolve()
        if not (args.baseline_include / "sol/sol.hpp").is_file():
            parser.error("Expected sol/sol.hpp under the baseline include directory")
    os.chdir(ROOT)
    commands = {}
    for vm, std in CASES:
        if not (args.measure_only and args.pch):
            current = configure(args, vm, std)
        if args.pch:
            create, reuse = pch_commands(args, vm, std)
            # Match the real compiler's include search flags for all variants.
            current = reuse.copy()
            for flag in ("-include-pch", "-include"):
                pos = current.index(flag)
                del current[pos:pos + 2]
            current[current.index("-o") + 1] = str(args.output / f"{vm}-{std}" / "timed.o")
            commands[vm, std, "pch-create"] = create
            commands[vm, std, "pch-reuse"] = reuse
        commands[vm, std, "current"] = current
        if args.baseline_include:
            baseline = current.copy()
            baseline[baseline.index("-Iinclude")] = "-I" + str(args.baseline_include)
            commands[vm, std, "baseline"] = baseline
    samples = {key: [] for key in commands}
    with (args.output / "compile.csv").open("w", newline="") as stream:
        writer = csv.writer(stream, lineterminator="\n")
        writer.writerow(["runtime", "standard", "headers", "sample", "seconds", "peak_rss_mib"])
        for index in range(args.samples + 1):
            for key in commands if index % 2 == 0 else reversed(commands):
                seconds, mib = measure(commands[key])
                if index:  # Discard one warm-up per configuration.
                    samples[key].append((seconds, mib))
                    writer.writerow([*key, index, f"{seconds:.6f}", f"{mib:.3f}"])
                    stream.flush()
    for (vm, std, headers), rows in samples.items():
        elapsed, peak = map(statistics.median, zip(*rows))
        print(f"{headers} {vm} C++{std}: {elapsed:.3f} s, {peak:.1f} MiB median peak RSS")


if __name__ == "__main__":
    main()
