import sys
import time
from pathlib import Path

HEAP = (0x500000000, 0x780000000)
SPILL = (0x1000000000, 0x3000000000)
GIB = 1 << 30


def fields(path):
    return dict(line.split(":", 1) for line in path.read_text().splitlines() if ":" in line)


def kib(value):
    return int(value.split()[0]) if value else 0


def processes():
    for directory in Path("/proc").iterdir():
        if not directory.name.isdigit():
            continue
        try:
            status = fields(directory / "status")
        except OSError:
            continue
        yield kib(status.get("VmRSS")) + kib(status.get("VmSwap")), status["Name"].strip(), directory


def mapped(directory):
    count = heap = spill = 0
    for line in (directory / "maps").read_text().splitlines():
        count += 1
        span, protection = line.split()[:2]
        start, end = (int(part, 16) for part in span.split("-"))
        if protection.startswith("rw"):
            heap += end - start if HEAP[0] <= start < HEAP[1] else 0
            spill += end - start if SPILL[0] <= start < SPILL[1] else 0
    return count, heap / GIB, spill / GIB


def sample():
    memory = fields(Path("/proc/meminfo"))
    swap = kib(memory["SwapTotal"]) - kib(memory["SwapFree"])
    parts = [f"available {kib(memory['MemAvailable']) / 1048576:.1f}G swap {swap / 1048576:.1f}G"]
    for size, name, directory in sorted(processes(), key=lambda entry: entry[0], reverse=True)[:3]:
        try:
            count, heap, spill = mapped(directory)
        except OSError:
            continue
        parts.append(f"{name} {size / 1048576:.1f}G heap {heap:.1f}G+{spill:.1f}G maps {count}")
    return time.strftime("%H:%M:%S ", time.gmtime()) + " | ".join(parts)


with open(sys.argv[1], "a", buffering=1) as log:
    while True:
        log.write(sample() + "\n")
        time.sleep(30)
