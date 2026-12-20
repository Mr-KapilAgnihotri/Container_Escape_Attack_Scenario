#!/usr/bin/env python3
"""Measure container startup latency, RAM/CPU density (1/5/10 containers), and image footprint."""

import argparse
import csv
import json
import statistics
import subprocess
import time
import urllib.request

BASE_PORT = 15100
SCALES = [1, 5, 10]
STARTUP_RUNS = 5


def run(cmd: list[str]) -> str:
    return subprocess.check_output(cmd, text=True).strip()


def wait_http(port: int, timeout: float = 20.0) -> float:
    start = time.perf_counter()
    url = f"http://127.0.0.1:{port}/"
    while time.perf_counter() - start < timeout:
        try:
            with urllib.request.urlopen(url, timeout=1) as resp:
                if resp.status == 200:
                    return (time.perf_counter() - start) * 1000.0
        except Exception:
            time.sleep(0.05)
    raise TimeoutError(f"Container on port {port} did not return HTTP 200 within {timeout}s")


def parse_mib(mem_str: str) -> float:
    used = mem_str.split("/")[0].strip()
    if used.endswith("GiB"):
        return float(used[:-3]) * 1024.0
    if used.endswith("MiB"):
        return float(used[:-3])
    if used.endswith("KiB"):
        return float(used[:-3]) / 1024.0
    if used.endswith("B"):
        return float(used[:-1]) / (1024.0 * 1024.0)
    return 0.0


def start_container(name: str, port: int, image: str) -> None:
    run([
        "docker", "run", "-d", "--rm",
        "--name", name,
        "-p", f"{port}:5000",
        "-e", "FLAG_1=bench1",
        "-e", "FLAG_2=bench2",
        "-e", "FLAG_3=bench3",
        image,
    ])


def measure_startup(image: str) -> tuple[float, float]:
    latencies = []
    for i in range(STARTUP_RUNS):
        name = f"bench-start-{i}"
        port = BASE_PORT + i
        try:
            t0 = time.perf_counter()
            start_container(name, port, image)
            wait_http(port)
            latencies.append((time.perf_counter() - t0) * 1000.0)
        finally:
            subprocess.run(["docker", "rm", "-f", name], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    std = statistics.stdev(latencies) if len(latencies) > 1 else 0.0
    return statistics.mean(latencies), std


def measure_density(image: str, count: int) -> dict:
    names = [f"bench-scale-{i}" for i in range(count)]
    try:
        for i, name in enumerate(names):
            start_container(name, BASE_PORT + i, image)
        for i in range(count):
            wait_http(BASE_PORT + i)
        time.sleep(2)

        raw = run(["docker", "stats", "--no-stream", "--format", "{{json .}}", *names])
        rows = [json.loads(line) for line in raw.splitlines() if line.strip()]
        mems = [parse_mib(r["MemUsage"]) for r in rows]
        cpus = [float(r["CPUPerc"].rstrip("%")) for r in rows]
        return {
            "instances": count,
            "total_ram_mib": round(sum(mems), 2),
            "avg_ram_mib": round(statistics.mean(mems), 2),
            "total_cpu_pct": round(sum(cpus), 2),
        }
    finally:
        subprocess.run(["docker", "rm", "-f", *names], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main() -> None:
    parser = argparse.ArgumentParser(description="Benchmark ops-portal container density and startup")
    parser.add_argument("--image", default="docker-web-entry:latest", help="Docker image to benchmark")
    parser.add_argument("--out", default="benchmark_results.csv", help="Output CSV filename")
    args = parser.parse_args()

    vm_mem = run(["free", "-m"]).splitlines()[1].split()
    vm_total_mb, vm_used_mb = vm_mem[1], vm_mem[2]
    img_size = run(["docker", "images", args.image, "--format", "{{.Size}}"])

    mean_ms, std_ms = measure_startup(args.image)
    results = [measure_density(args.image, n) for n in SCALES]

    with open(args.out, "w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(
            fh, fieldnames=["instances", "total_ram_mib", "avg_ram_mib", "total_cpu_pct"]
        )
        writer.writeheader()
        writer.writerows(results)

    print(f"Host VM RAM (total / used): {vm_total_mb} MB / {vm_used_mb} MB")
    print(f"Container image size ({args.image}): {img_size}")
    print(f"Container startup to HTTP 200 (n={STARTUP_RUNS}): {mean_ms:.1f} ms +/- {std_ms:.1f} ms\n")
    print("| Container Instances | Total RAM (MiB) | Avg RAM / Container (MiB) | Total Idle CPU (%) |")
    print("| :--- | :--- | :--- | :--- |")
    for r in results:
        print(
            f"| {r['instances']} | {r['total_ram_mib']} | {r['avg_ram_mib']} | {r['total_cpu_pct']} |"
        )
    print(f"\nSaved CSV to {args.out}")


if __name__ == "__main__":
    main()
