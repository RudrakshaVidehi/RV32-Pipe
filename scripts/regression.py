"""Run the existing SystemVerilog benches with the installed Vivado XSim."""
import argparse
import concurrent.futures
import os
from pathlib import Path
import re
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "build" / "regression"
SOURCES = ROOT / "RV32-Pipe.srcs"
RTL = sorted((SOURCES / "sources_1" / "new").glob("*.sv"))


def run_test(test, bin_dir):
    name = test.stem
    work = OUT / name
    work.mkdir(parents=True, exist_ok=True)
    image = ROOT / "programs" / "demo.mem"
    if image.is_file():
        shutil.copyfile(image, work / image.name)
    simulation_args = [name, "-runall"]
    if name == "riscv_cpu_tb":
        shutil.copyfile(ROOT / "scripts" / "cpu_wave.tcl", work / "cpu_wave.tcl")
        simulation_args = [name, "-tclbatch", "cpu_wave.tcl", "-wdb", "cpu.wdb"]
    commands = (
        ("compile", "xvlog", ["-sv", *map(str, RTL), str(test)]),
        ("elaborate", "xelab", ["-debug", "typical", name, "-s", name]),
        ("simulate", "xsim", simulation_args),
    )
    for stage, tool, args in commands:
        log = work / f"{stage}.txt"
        with log.open("wb") as stdout:
            try:
                result = subprocess.run(
                    [str(bin_dir / f"{tool}.bat"), *args], cwd=work, stdout=stdout,
                    stderr=subprocess.STDOUT, timeout=180, check=False
                )
            except subprocess.TimeoutExpired:
                return f"{name} FAIL {stage} timed out ({log})"
        output = log.read_text(encoding="utf-8", errors="replace")
        if result.returncode or re.search(r"(?im)^\s*(error|fatal|failure):|\bFAIL\b", output):
            return f"{name} FAIL {stage} ({log})"
        if stage == "simulate" and "$finish" not in output:
            return f"{name} FAIL simulation did not reach finish ({log})"
    return f"{name} PASS"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tests", nargs="*", help="Testbench module names. Default: all.")
    parser.add_argument("--bin", type=Path, default=os.environ.get(
        "VIVADO_BIN", r"D:\AMD\2026.1\Vivado\bin"))
    parser.add_argument("--jobs", type=int, default=2)
    options = parser.parse_args()
    tests = sorted((SOURCES / "sim_1" / "new").glob("*_tb.sv"))
    names = {test.stem for test in tests}
    if set(options.tests) - names or options.jobs < 1:
        parser.error("unknown testbench name or nonpositive job count")
    if not (options.bin / "xsim.bat").is_file():
        parser.error("set --bin to the Vivado bin directory")
    if options.tests:
        tests = [test for test in tests if test.stem in options.tests]
    with concurrent.futures.ThreadPoolExecutor(max_workers=options.jobs) as pool:
        results = []
        for line in pool.map(lambda test: run_test(test, options.bin.resolve()), tests):
            print(line, flush=True)
            results.append(line)
    summary = "summary.txt" if not options.tests else "selected-summary.txt"
    (OUT / summary).write_text("\n".join(results) + "\n", encoding="utf-8")
    return int(any(" FAIL " in line for line in results))


if __name__ == "__main__":
    raise SystemExit(main())
