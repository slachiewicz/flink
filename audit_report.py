"""Check report claims against captured run manifests and current Git metadata."""
import json
import re
import subprocess
from pathlib import Path


def run(*args):
    return subprocess.check_output(args, text=True).strip()


def load(path):
    return json.loads(Path(path).read_text())

fast = load("reports/fast.json")["runs"]
full = load("reports/all.json")["runs"]
stock = load("stock/reports/all.json")["runs"]
mutations = load("reports/mutations.json")["runs"]
protocol = load("reports/protocol-expansion/results.json")["runs"]
protocol_stock = load("reports/protocol-expansion/stock/results.json")["runs"]
assert len(fast) == 15, len(fast)
assert len(full) == 70, len(full)
assert len(stock) == 70, len(stock)
assert all(x["actual"] == x["expected"] for x in fast + full + stock + mutations)
assert all(x["actual"] != "inconclusive" for x in fast + full + stock + mutations)
assert len(protocol) == 16, len(protocol)
assert len(protocol_stock) == 16, len(protocol_stock)
assert all(x["actual"] == x["expected"] for x in protocol + protocol_stock)
assert all(x["complete"] for x in protocol + protocol_stock)
assert [(x["case"], x["actual"], x["generated_states"], x["distinct_states"], x["depth"])
        for x in protocol] == [
    (x["case"], x["actual"], x["generated_states"], x["distinct_states"], x["depth"])
    for x in protocol_stock
]

report = Path("FINAL-REPORT.md").read_text()
assert "15 fast runs" in report
assert "70 extended runs" in report
head = run("git", "rev-parse", "HEAD")
branch = run("git", "branch", "--show-current")
upstream = run("git", "rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{upstream}")
assert branch == "review-fixes", branch
assert upstream == "origin/review-fixes", upstream
assert "faeb1f338ba1035e5e5016d6ff77910408839e70" in report, "report must identify audited baseline"
assert "no remotes configured" not in report
print(f"report audit passed: fast={len(fast)}, extended={len(full)}, stock={len(stock)}, mutations={len(mutations)}, protocol={len(protocol)}/{len(protocol_stock)}")
print(f"git source: {branch} at {head}, tracking {upstream}")
