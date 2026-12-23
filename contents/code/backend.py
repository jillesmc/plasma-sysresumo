#!/usr/bin/env python3
"""System summary backend for com.jilles.systemglance.

Contract: stdlib only; prints ONE JSON object with raw values (bytes, %,
degrees C, booleans); errors go to stderr with a non-zero exit. The QML side
formats everything with the system locale and theme.
"""
import glob
import json
import os
import subprocess
import sys
import time


def read(path: str) -> str:
    with open(path, encoding="ascii", errors="replace") as fh:
        return fh.read().strip()


def cpu() -> dict:
    def sample():
        fields = [int(x) for x in read("/proc/stat").splitlines()[0].split()[1:]]
        idle = fields[3] + fields[4]  # idle + iowait
        return idle, sum(fields)

    idle1, total1 = sample()
    time.sleep(0.25)
    idle2, total2 = sample()
    busy = 1.0 - (idle2 - idle1) / max(1, total2 - total1)
    load1, load5, load15 = os.getloadavg()
    return {"percent": round(busy * 100, 1), "load": [load1, load5, load15], "cores": os.cpu_count() or 1}


def memory() -> dict:
    info = {}
    for line in read("/proc/meminfo").splitlines():
        key, value = line.split(":", 1)
        info[key] = int(value.split()[0]) * 1024
    total, avail = info["MemTotal"], info["MemAvailable"]
    swap_total, swap_free = info.get("SwapTotal", 0), info.get("SwapFree", 0)
    return {"total": total, "used": total - avail, "swapTotal": swap_total, "swapUsed": swap_total - swap_free}


def disks() -> list:
    out, seen = [], set()
    for mount in ("/", "/home"):
        try:
            st = os.statvfs(mount)
        except OSError:
            continue
        key = (st.f_blocks, st.f_frsize)  # btrfs subvolumes share the same pool
        if key in seen:
            continue
        seen.add(key)
        total = st.f_blocks * st.f_frsize
        free = st.f_bavail * st.f_frsize
        out.append({"mount": mount, "total": total, "used": total - free})
    return out


def cpu_temp():
    for hw in glob.glob("/sys/class/hwmon/hwmon*"):
        try:
            name = read(f"{hw}/name")
        except OSError:
            continue
        if name not in ("coretemp", "k10temp", "zenpower"):
            continue
        for label_file in sorted(glob.glob(f"{hw}/temp*_label")):
            label = read(label_file)
            if label.startswith(("Package id", "Tctl", "Tdie")):
                return int(read(label_file.replace("_label", "_input"))) / 1000
        inputs = sorted(glob.glob(f"{hw}/temp*_input"))
        if inputs:
            return int(read(inputs[0])) / 1000
    return None


def nvidia_gpu():
    """Never wake a runtime-suspended dGPU: nvidia-smi would power it up."""
    dev = None
    for d in glob.glob("/sys/bus/pci/devices/*"):
        try:
            if read(f"{d}/vendor") == "0x10de" and read(f"{d}/class").startswith(("0x0300", "0x0302")):
                dev = d
                break
        except OSError:
            continue
    if dev is None:
        return None
    try:
        state = read(f"{dev}/power/runtime_status")
    except OSError:
        state = "unknown"
    gpu = {"present": True, "active": state == "active", "name": None,
           "temp": None, "util": None, "memUsed": None, "memTotal": None}
    if not gpu["active"]:
        return gpu
    try:
        res = subprocess.run(
            ["nvidia-smi", "--query-gpu=name,temperature.gpu,utilization.gpu,memory.used,memory.total",
             "--format=csv,noheader,nounits"],
            capture_output=True, text=True, timeout=3)
        name, temp, util, mem_used, mem_total = [x.strip() for x in res.stdout.splitlines()[0].split(",")]
        gpu.update(name=name, temp=float(temp), util=float(util),
                   memUsed=int(mem_used) * 1024 * 1024, memTotal=int(mem_total) * 1024 * 1024)
    except (OSError, subprocess.SubprocessError, ValueError, IndexError):
        pass  # keep "active" with unknown details
    return gpu


def main() -> int:
    try:
        data = {"cpu": cpu(), "memory": memory(), "disks": disks(),
                "cpuTemp": cpu_temp(), "gpu": nvidia_gpu()}
        json.dump(data, sys.stdout)
    except Exception as exc:
        print(f"backend error: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
