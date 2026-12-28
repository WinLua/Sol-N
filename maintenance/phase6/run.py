#!/usr/bin/env python3
"""Compare XMake C++20 binding builds with the same Lua workload."""
import argparse
import csv
import os
from pathlib import Path
import re
import shlex
import shutil
import statistics
import subprocess
import sys
import time

PROJECT = Path(__file__).resolve().parent
SOL_ROOT = PROJECT.parents[1]
VARIANTS = ("headers", "pch", "compiled")


def replay_peak(log, project):
    """Measure compiler RSS in serial replays of the actual XMake commands."""
    commands = [
        shlex.split(line) for line in log.splitlines()
        if " -c " in line and " -o " in line
    ]
    if not commands:
        raise RuntimeError("No compiler invocations in XMake output")
    peaks = []
    previous = Path.cwd()
    try:
        os.chdir(project)
        for command in sorted(commands, key=lambda args: "c++-header" not in args):
            pid = os.posix_spawnp(command[0], command, os.environ)
            _, status, usage = os.wait4(pid, 0)
            if status or not usage.ru_maxrss:
                raise RuntimeError(f"Compilation or RSS measurement failed: {command}")
            peaks.append(usage.ru_maxrss / (1024**2 if sys.platform == "darwin" else 1024))
    finally:
        os.chdir(previous)
    return max(peaks), commands


def run_case(args, runtime, variant, sample):
    folder = args.output / f"{runtime}-{variant}-{sample}"
    folder.mkdir()
    project = folder / "project"
    project.mkdir()
    shutil.copytree(PROJECT / "src", project / "src")
    for filename in ("xmake.lua", "pch.hpp"):
        shutil.copy2(PROJECT / filename, project)
    env = dict(os.environ, XMAKE_CONFIGDIR=str(folder / "config"), XMAKE_STATS="false")

    def xmake(label, *options):
        start = time.perf_counter()
        result = subprocess.run(
            [args.xmake, options[0], "-P", ".", *options[1:]],
            cwd=project, env=env, text=True,
            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        )
        elapsed = time.perf_counter() - start
        (folder / (label + ".log")).write_text(result.stdout)
        if result.returncode:
            raise RuntimeError(f"Failed {label}, see {folder / (label + '.log')}")
        return elapsed, result.stdout

    xmake("configure", "f", "-c", "-y", "-m", "release", "-o", "build",
          f"--variant={variant}", f"--lua_runtime={runtime}",
          f"--lua_prefix={args.prefixes / runtime}", f"--sol_root={SOL_ROOT}")
    clean_seconds, clean_log = xmake("clean", "build", "-v", "-j", str(args.jobs))
    _, runtime_log = xmake("execution", "run", "phase6")
    match = re.search(r"((?:LuaJIT|Lua) [^|]+) \| checksum (\d+) \| ([\d.]+) ns/step", runtime_log)
    if match is None or int(match[2]) != 2_160_000:
        raise RuntimeError(f"Unexpected correctness result: {runtime_log}")
    if (runtime == "luajit") != match[1].startswith("LuaJIT "):
        raise RuntimeError(f"Unexpected Lua runtime: {runtime_log}")

    # Change one binding implementation after the full build.
    with (project / "src/callbacks.cpp").open("a") as source:
        source.write("\n// Incremental benchmark edit.\n")
    incremental_seconds, incremental_log = xmake("incremental", "build", "-v", "-j", str(args.jobs))
    _, updated_log = xmake("incremental-execution", "run", "phase6")
    if "| checksum 2160000 |" not in updated_log:
        raise RuntimeError("Incremental rebuild changed the workload result")

    binary, = (project / "build").glob("*/*/release/phase6")
    archive_bytes = sum(file.stat().st_size for file in binary.parent.glob("libsol-n-experimental.a"))
    pch_bytes = sum(file.stat().st_size for file in (project / "build").rglob("*.pch"))
    clean_rss, clean_commands = replay_peak(clean_log, project)
    incremental_rss, incremental_commands = replay_peak(incremental_log, project)
    if len(clean_commands) != (7 if variant == "headers" else 8):
        raise RuntimeError("Unexpected number of clean compiler invocations")
    if len(incremental_commands) != 1 or not incremental_commands[0][-1].endswith("callbacks.cpp"):
        raise RuntimeError("Expected to recompile only the callback binding")
    if variant == "compiled" and not archive_bytes:
        raise RuntimeError("Static archive missing")
    if variant == "pch" and (not pch_bytes or "-include-pch" not in incremental_commands[0]):
        raise RuntimeError("XMake did not reuse the PCH")
    return (runtime, variant, sample, clean_seconds, clean_rss, incremental_seconds, incremental_rss,
            binary.stat().st_size, archive_bytes, pch_bytes, float(match[3]))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--prefixes", required=True, type=Path)
    parser.add_argument("--xmake", default="xmake")
    parser.add_argument("--jobs", default=4, type=int)
    parser.add_argument("--samples", default=3, type=int)
    parser.add_argument("--runtime", choices=("lua55", "luajit"))
    parser.add_argument("--variant", choices=VARIANTS)
    args = parser.parse_args()
    if sys.platform != "darwin" or args.samples < 1 or args.jobs < 1:
        parser.error("Requires macOS and positive sample and job counts")
    args.output = args.output.resolve()
    args.prefixes = args.prefixes.resolve()
    args.output.mkdir(parents=True)
    cases = [(runtime, variant)
             for runtime in ((args.runtime,) if args.runtime else ("lua55", "luajit"))
             for variant in ((args.variant,) if args.variant else VARIANTS)]
    samples = {case: [] for case in cases}
    with (args.output / "results.csv").open("w", newline="") as file:
        writer = csv.writer(file, lineterminator="\n")
        writer.writerow(("runtime", "variant", "sample", "clean_s", "clean_compiler_peak_mib",
                         "incremental_s", "incremental_compiler_peak_mib", "binary_bytes",
                         "archive_bytes", "pch_bytes", "runtime_ns_step"))
        for sample in range(1, args.samples + 1):
            for case in cases if sample % 2 else reversed(cases):
                row = run_case(args, *case, sample)
                writer.writerow(row)
                file.flush()
                samples[case].append(row[3:])
                print(*case, sample, "completed", flush=True)
    for case, rows in samples.items():
        print(*case, *(round(statistics.median(column), 3) for column in zip(*rows)))


if __name__ == "__main__":
    main()
