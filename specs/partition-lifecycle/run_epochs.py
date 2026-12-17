#!/usr/bin/env python3
"""Check whether an older registration timer can decide cleanup in a newer epoch."""

import hashlib
import json
import platform
import re
import subprocess
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = Path("specs/partition-lifecycle/PartitionTimerEpochs.tla")
CONFIGS = Path("specs/partition-lifecycle/configs")
REPORTS = Path("reports/FLINK-39414/epochs")
RUNS = [
    ("two-epochs-current.cfg", "counterexample", "CleanupTriggeredByLatestLoss"),
    ("two-epochs-fenced.cfg", "verified", None),
]


def sha(path):
    return hashlib.sha256((ROOT / path).read_bytes()).hexdigest()


def main():
    REPORTS.mkdir(parents=True, exist_ok=True)
    records = []
    valid = True
    for config, expected, property_name in RUNS:
        stem = Path(config).stem
        cfg = CONFIGS / config
        command = [
            "java", "-Xmx512m", "-XX:+UseParallelGC", "-cp", ".build:tla2tools.jar",
            "tlc2.TLC", "-workers", "1", "-fp", "0", "-seed", "1",
            "-metadir", str(REPORTS / "states" / stem), "-deadlock",
            "-config", str(cfg), str(SPEC),
        ]
        start = time.monotonic()
        result = subprocess.run(command, cwd=ROOT, text=True, capture_output=True)
        duration = time.monotonic() - start
        output = result.stdout + result.stderr
        (REPORTS / f"{stem}.log").write_text(output)
        counts = re.search(r"(\d+) states generated, (\d+) distinct states found", output)
        depth = re.search(r"depth of the complete state graph search is (\d+)", output)
        if expected == "counterexample":
            witness = (
                f"Invariant {property_name} is violated." in output
                and "/\\ latestEpoch = 2" in output
                and "/\\ cleanupTriggeredBy = 1" in output
            )
            actual = "expected-model-counterexample" if result.returncode == 12 and witness else "unexpected-result"
        else:
            actual = "verified" if result.returncode == 0 and "No error has been found" in output else "unexpected-result"
        record = {
            "case": "FLINK-39414-multi-epoch",
            "specification": str(SPEC),
            "specification_sha256": sha(SPEC),
            "configuration": str(cfg),
            "configuration_sha256": sha(cfg),
            "command": command,
            "tool": "TLC 2.19 (pinned tla2tools.jar)",
            "java": subprocess.run(["java", "-version"], capture_output=True, text=True).stderr.splitlines()[0],
            "host": platform.platform(),
            "workers": 1,
            "heap_limit": "512 MiB",
            "generated_states": int(counts.group(1)) if counts else None,
            "distinct_states": int(counts.group(2)) if counts else None,
            "depth": int(depth.group(1)) if depth else None,
            "duration_seconds": round(duration, 3),
            "return_code": result.returncode,
            "expected": expected,
            "actual": actual,
            "raw_output": str(REPORTS / f"{stem}.log"),
        }
        (REPORTS / f"{stem}.json").write_text(json.dumps(record, indent=2) + "\n")
        print(f"{config}: {actual}; states={record['generated_states']}, distinct={record['distinct_states']}, depth={record['depth']}")
        records.append(record)
        valid = valid and actual != "unexpected-result"

    (REPORTS / "results.json").write_text(json.dumps(records, indent=2) + "\n")
    lines = [
        "# Two-epoch timer experiment",
        "",
        "The current-policy violation is a bounded counterexample to a proposed timeout-reset property, not proof of a Flink defect. Whether the timeout should reset on each JobManager loss needs an explicit contract decision.",
        "",
        "| Policy | Expected | Result | States / distinct | Depth | Raw output |",
        "|---|---|---|---:|---:|---|",
    ]
    for item in records:
        lines.append(
            f"| `{Path(item['configuration']).name}` | {item['expected']} | {item['actual']} | "
            f"{item['generated_states']} / {item['distinct_states']} | {item['depth']} | `{item['raw_output']}` |"
        )
    lines += [
        "",
        f"Model SHA-256: `{records[0]['specification_sha256']}`. Tool: {records[0]['tool']}; Java: {records[0]['java']}; host: {records[0]['host']}.",
        "",
        "The actual-policy trace has loss 1, reconnect, loss 2, then timer 1 requests cleanup while timer 2 is still pending. The Java test `java/partition-timer-epoch.patch` reproduces this ordering in the isolated TaskExecutor test fixture.",
        "",
    ]
    (REPORTS / "results.md").write_text("\n".join(lines))
    raise SystemExit(0 if valid else 1)


if __name__ == "__main__":
    main()
