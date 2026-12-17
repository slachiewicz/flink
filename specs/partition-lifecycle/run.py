#!/usr/bin/env python3
"""Run the bounded partition lifecycle TLC matrix and preserve raw evidence."""

import hashlib
import json
import platform
import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SPEC = Path("specs/partition-lifecycle/PartitionRetention.tla")
CONFIGS = Path("specs/partition-lifecycle/configs")
REPORTS = Path("reports/FLINK-39414")
SUCCESS = ["recovery-retain.cfg", "recovery-no-retain.cfg", "no-recovery.cfg"]
MUTATION = "mutant-early-release.cfg"


def sha(path):
    return hashlib.sha256((ROOT / path).read_bytes()).hexdigest()


def run(config):
    stem = Path(config).stem
    REPORTS.mkdir(parents=True, exist_ok=True)
    metadir = REPORTS / "states" / stem
    cmd = [
        "java",
        "-Xmx512m",
        "-XX:+UseParallelGC",
        "-cp",
        ".build:tla2tools.jar",
        "tlc2.TLC",
        "-workers",
        "1",
        "-fp",
        "0",
        "-seed",
        "1",
        "-metadir",
        str(metadir),
        "-deadlock",
        "-config",
        str(CONFIGS / config),
        str(SPEC),
    ]
    start = time.monotonic()
    result = subprocess.run(cmd, cwd=ROOT, text=True, capture_output=True)
    duration = time.monotonic() - start
    raw = result.stdout + result.stderr
    log_path = REPORTS / f"{stem}.log"
    log_path.write_text(raw)
    match = re.search(r"(\d+) states generated, (\d+) distinct states found", raw)
    depth = re.search(r"depth of the complete state graph search is (\d+)", raw)
    config_text = (ROOT / CONFIGS / config).read_text()
    properties = re.findall(r"^\s{4}([A-Za-z][A-Za-z0-9_]*)\s*$", config_text, re.MULTILINE)
    violation = "Invariant RetainedPartitionsRemainAvailable is violated." in raw
    if config == MUTATION:
        actual = "expected-counterexample" if result.returncode == 12 and violation else "unexpected-result"
    else:
        actual = "verified" if result.returncode == 0 and "No error has been found" in raw else "unexpected-result"
    record = {
        "case": "FLINK-39414",
        "specification": str(SPEC),
        "specification_sha256": sha(SPEC),
        "configuration": str(CONFIGS / config),
        "configuration_sha256": sha(CONFIGS / config),
        "command": cmd,
        "tool": "TLC 2.19 (pinned tla2tools.jar)",
        "java": subprocess.run(["java", "-version"], capture_output=True, text=True).stderr.splitlines()[0],
        "os": platform.platform(),
        "architecture": platform.machine(),
        "workers": 1,
        "heap_limit": "512 MiB",
        "seed": 1,
        "model_constants": {
            key: value.strip()
            for key, value in re.findall(r"^\s{4}(\w+)\s*=\s*(.+)$", config_text, re.MULTILINE)
        },
        "properties": properties,
        "fairness_and_assumptions": "ProgressSpec: weak fairness for one disconnect, reconnect, enabled retain, timer, task termination and release. No wall-clock bound; one recovery episode; two partitions.",
        "states_generated": int(match.group(1)) if match else None,
        "distinct_states": int(match.group(2)) if match else None,
        "search_depth": int(depth.group(1)) if depth else None,
        "duration_seconds": round(duration, 3),
        "return_code": result.returncode,
        "expected": "counterexample: RetainedPartitionsRemainAvailable" if config == MUTATION else "complete exploration; all configured properties hold",
        "actual": actual,
        "raw_output": str(log_path),
    }
    (REPORTS / f"{stem}.json").write_text(json.dumps(record, indent=2) + "\n")
    print(f"{config}: {actual}; states={record['states_generated']}, distinct={record['distinct_states']}, depth={record['search_depth']}")
    if actual in {"unexpected-result"}:
        return False
    return True


def main():
    selection = sys.argv[1] if len(sys.argv) > 1 else "all"
    configs = SUCCESS if selection == "all" else [MUTATION] if selection == "mutations" else None
    if configs is None:
        raise SystemExit("usage: run.py [all|mutations]")
    # A user-facing JSON manifest is generated from the same raw-run records.
    results = [run(config) for config in configs]
    records = [json.loads((REPORTS / f"{Path(c).stem}.json").read_text()) for c in configs]
    (REPORTS / f"{selection}.json").write_text(json.dumps(records, indent=2) + "\n")
    if selection in {"all", "mutations"}:
        normal_records = (
            records
            if selection == "all"
            else json.loads((REPORTS / "all.json").read_text())
        )
        mutations = json.loads((REPORTS / "mutations.json").read_text()) if (REPORTS / "mutations.json").exists() else []
        table = normal_records + mutations
        lines = [
            "# FLINK-39414 TLC run report",
            "",
            "Bounded protocol evidence only; this does not establish semantic equivalence with Flink or verify Flink as a whole.",
            "",
            "| Configuration | Expected | Result | States / distinct | Depth | Seconds | Raw output |",
            "|---|---|---|---:|---:|---:|---|",
        ]
        for item in table:
            lines.append(
                f"| `{Path(item['configuration']).name}` | {item['expected']} | {item['actual']} | "
                f"{item['states_generated']} / {item['distinct_states']} | {item['search_depth']} | "
                f"{item['duration_seconds']} | `{item['raw_output']}` |"
            )
        lines += [
            "",
            f"Model SHA-256: `{normal_records[0]['specification_sha256']}`",
            f"Tool: {normal_records[0]['tool']}; Java: {normal_records[0]['java']}; host: {normal_records[0]['os']}; workers: 1; heap: 512 MiB.",
            "",
            "Assumptions: one job, one TaskExecutor, one JobManager recovery episode and two partitions. Timer events abstract configured timeouts. Liveness assumes weak fairness of disconnect, reconnect, the enabled retain action, timer, task termination and release. A timer does not run before the retain action in the retained scenario; the no-retain scenario checks that cleanup is actually requested. The negative control intentionally ignores the cleanup marker and must violate `RetainedPartitionsRemainAvailable`.",
            "",
            "See `specs/partition-lifecycle/README.md` for source anchors, abstraction limits and the distinction between the Jira test-stability issue and a production correctness defect.",
            "",
        ]
        (REPORTS / "all.md").write_text("\n".join(lines))
    raise SystemExit(0 if all(results) else 1)


if __name__ == "__main__":
    main()
