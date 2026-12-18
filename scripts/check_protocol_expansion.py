#!/usr/bin/env python3
"""Run the five bounded Flink protocol probes and record raw TLC evidence."""
import hashlib
import argparse
import json
import pathlib
import platform
import re
import subprocess
import time

ROOT = pathlib.Path(__file__).resolve().parents[1]
REPORTS = ROOT / "reports/protocol-expansion"
REPORTS.mkdir(parents=True, exist_ok=True)
MODEL_CASES = [
    ("checkpoint-abort", "specs/checkpointing/CheckpointAbortLateAck.tla"),
    ("attempt-fencing", "specs/task-lifecycle/AttemptFencing.tla"),
    ("regional-restart", "specs/regional-failover/RegionalRestart.tla"),
    ("adaptive-fencing", "specs/leadership-fencing/AdaptiveRescaleFencing.tla"),
    ("partition-timers", "specs/partition-lifecycle/PartitionTimerEpochs.tla"),
]
CHECKS = [
    ("checkpoint-abort", "specs/checkpointing/configs/abort-late-ack.cfg", "verified", None),
    ("checkpoint-witness", "specs/checkpointing/configs/late-ack-witness.cfg", "counterexample", "NoLateAckWitness"),
    ("checkpoint-abort-mutant", "specs/checkpointing/configs/mutant-accept-late-ack.cfg", "counterexample", "AbortedNeverCompletes"),
    ("attempt-fencing", "specs/task-lifecycle/configs/attempt-fencing.cfg", "verified", None),
    ("attempt-witness", "specs/task-lifecycle/configs/old-response-witness.cfg", "counterexample", "NoOldResponseReachabilityWitness"),
    ("attempt-fencing-mutant", "specs/task-lifecycle/configs/mutant-ignore-attempt.cfg", "counterexample", "OldResponseCannotFailSuccessor"),
    ("regional-restart", "specs/regional-failover/configs/restart-closure.cfg", "verified", None),
    ("regional-restart-mutant", "specs/regional-failover/configs/mutant-start-with-missing-input.cfg", "counterexample", "RestartedRegionsHaveAvailableInputs"),
    ("adaptive-fencing", "specs/leadership-fencing/configs/callback-fenced.cfg", "verified", None),
    ("adaptive-leader-fence-only", "specs/leadership-fencing/configs/leadership-fence-only.cfg", "verified", None),
    ("adaptive-state-fence-only", "specs/leadership-fencing/configs/state-fence-only.cfg", "verified", None),
    ("adaptive-rescale-state", "specs/leadership-fencing/configs/rescale-state-fenced.cfg", "verified", None),
    ("adaptive-rescale-mutant", "specs/leadership-fencing/configs/mutant-no-state-fence.cfg", "counterexample", "CallbackAppliedOnlyToCapturedContext"),
    ("adaptive-fencing-mutant", "specs/leadership-fencing/configs/mutant-no-callback-fences.cfg", "counterexample", "CallbackAppliedOnlyToCapturedContext"),
    ("partition-current", "specs/partition-lifecycle/configs/two-epochs-current.cfg", "counterexample", "CleanupTriggeredByLatestLoss"),
    ("partition-fenced", "specs/partition-lifecycle/configs/two-epochs-fenced.cfg", "verified", None),
]


def sha(path):
    return hashlib.sha256(pathlib.Path(path).read_bytes()).hexdigest()


STOCK = False
OUT = REPORTS


def parse_tla():
    if not STOCK:
        subprocess.run(["python3", "local.py"], cwd=ROOT, check=True)
    lines = []
    for name, spec in MODEL_CASES:
        result = subprocess.run(
            ["java", "-cp", "tla2tools.jar", "tla2sany.SANY", spec],
            cwd=ROOT,
            text=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
        )
        lines.extend([f"### {name}: exit {result.returncode}", result.stdout])
        if result.returncode:
            (OUT / "sany.log").write_text("\n".join(lines))
            raise SystemExit(f"SANY failed parsing {spec}")
    (OUT / "sany.log").write_text("\n".join(lines))


def run_one(key, config, expected, expected_property):
    model_key = {
        "checkpoint-abort": "checkpoint-abort",
        "checkpoint-witness": "checkpoint-abort",
        "checkpoint-abort-mutant": "checkpoint-abort",
        "attempt-fencing": "attempt-fencing",
        "attempt-witness": "attempt-fencing",
        "attempt-fencing-mutant": "attempt-fencing",
        "regional-restart": "regional-restart",
        "regional-restart-mutant": "regional-restart",
        "adaptive-fencing": "adaptive-fencing",
        "adaptive-leader-fence-only": "adaptive-fencing",
        "adaptive-state-fence-only": "adaptive-fencing",
        "adaptive-rescale-state": "adaptive-fencing",
        "adaptive-rescale-mutant": "adaptive-fencing",
        "adaptive-fencing-mutant": "adaptive-fencing",
        "partition-current": "partition-timers",
        "partition-fenced": "partition-timers",
    }[key]
    spec_path = ROOT / dict(MODEL_CASES)[model_key]
    config_path = ROOT / config
    log_path = OUT / f"{key}.log"
    classpath = "tla2tools.jar" if STOCK else ".build:tla2tools.jar"
    command = [
        "java", "-Xmx512m", "-XX:+UseParallelGC", "-cp", classpath,
        "tlc2.TLC", "-metadir", f"states/{'stock-' if STOCK else ''}protocol-expansion-{key}", "-workers", "1",
        "-fp", "0", "-seed", "1", "-deadlock", "-config", config,
        str(spec_path.relative_to(ROOT).with_suffix("")),
    ]
    start = time.monotonic()
    try:
        result = subprocess.run(
            command, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
            text=True, timeout=90,
        )
        output = result.stdout
        exit_code = result.returncode
    except subprocess.TimeoutExpired as exc:
        partial = exc.stdout or ""
        if isinstance(partial, bytes):
            partial = partial.decode(errors="replace")
        output = partial + "\nTLC timed out after 90 seconds\n"
        exit_code = None
    log_path.write_text(output)
    if exit_code == 0 and "Model checking completed. No error has been found." in output:
        actual = "verified"
    elif (
        expected == "counterexample"
        and exit_code in (12, 13)
        and expected_property in output
        and "The behavior up to this point" in output
    ):
        actual = "counterexample"
    elif exit_code is None:
        actual = "limit"
    elif "Parsing or semantic analysis failed" in output:
        actual = "invalid"
    else:
        actual = "inconclusive"
    generated = re.findall(r"([\d,]+) states generated", output)
    distinct = re.findall(r"([\d,]+) distinct states found", output)
    depths = re.findall(r"depth of the complete state graph search is (\d+)", output)
    row = {
        "case": key,
        "specification": str(spec_path.relative_to(ROOT)),
        "specification_sha256": sha(spec_path),
        "configuration": config,
        "configuration_sha256": sha(config_path),
        "model_constants": config_path.read_text(),
        "expected": expected,
        "actual": actual,
        "expected_property": expected_property,
        "exit_code": exit_code,
        "workers": 1,
        "duration_seconds": round(time.monotonic() - start, 3),
        "generated_states": int(generated[-1].replace(",", "")) if generated else None,
        "distinct_states": int(distinct[-1].replace(",", "")) if distinct else None,
        "depth": int(depths[-1]) if depths else None,
        "tool": "TLC 2.19 (unmodified stock JAR)" if STOCK else "TLC 2.19 (local FPSet substitution)",
        "command": " ".join(command),
        "raw_output": str(log_path.relative_to(ROOT)),
        "raw_output_sha256": sha(log_path),
        "complete": actual in {"verified", "counterexample"},
    }
    print(f"{key}: {actual}, states={row['generated_states']}/{row['distinct_states']}, depth={row['depth']}")
    return row


def main():
    global STOCK, OUT
    parser = argparse.ArgumentParser()
    parser.add_argument("--stock", action="store_true", help="use unmodified TLC JAR")
    STOCK = parser.parse_args().stock
    if STOCK:
        OUT = REPORTS / "stock"
        OUT.mkdir(parents=True, exist_ok=True)
    parse_tla()
    rows = [run_one(*check) for check in CHECKS]
    manifest = {
        "source_revision": "ca17e52868e2da8995c9d7a2dcb942c083a28bc1",
        "tool_version": "TLC 2.19",
        "model_runtime": "unmodified stock single-worker TLC JAR" if STOCK else "local single-worker FPSet substitution; source and class hashes recorded in root reports",
        "environment": {
            "os": platform.platform(),
            "architecture": platform.machine(),
            "python": platform.python_version(),
            "java_version": subprocess.run(["java", "-version"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True).stdout.strip(),
            "tla2tools_sha256": sha(ROOT / "tla2tools.jar"),
        },
        "runs": rows,
    }
    (OUT / "results.json").write_text(json.dumps(manifest, indent=2) + "\n")
    lines = [
        "# Bounded protocol expansion results", "",
        "Expected counterexamples are negative controls. These results cover finite abstract models only.", "",
        "| Run | Expected | Actual | States generated / distinct | Depth | Seconds | Raw output |",
        "|---|---|---|---:|---:|---:|---|",
    ]
    for row in rows:
        lines.append(
            f"| `{row['case']}` | {row['expected']} | {row['actual']} | "
            f"{row['generated_states']} / {row['distinct_states']} | {row['depth']} | "
            f"{row['duration_seconds']} | `{row['raw_output']}` |"
        )
    (OUT / "results.md").write_text("\n".join(lines) + "\n")
    if any(row["actual"] != row["expected"] for row in rows):
        raise SystemExit("one or more protocol model outcomes differed from expectation")


if __name__ == "__main__":
    main()
