# Two-epoch timer experiment

The current-policy violation is a bounded counterexample to a proposed timeout-reset property, not proof of a Flink defect. Whether the timeout should reset on each JobManager loss needs an explicit contract decision.

| Policy | Expected | Result | States / distinct | Depth | Raw output |
|---|---|---|---:|---:|---|
| `two-epochs-current.cfg` | counterexample | expected-model-counterexample | 11 / 9 | 5 | `reports/FLINK-39414/epochs/two-epochs-current.log` |
| `two-epochs-fenced.cfg` | verified | verified | 44 / 26 | 9 | `reports/FLINK-39414/epochs/two-epochs-fenced.log` |

Model SHA-256: `6287945a8b194f64741f293175e0d99d27cd8d88845e95da16e95cc0af7f7d81`. Tool: TLC 2.19 (pinned tla2tools.jar); Java: openjdk version "27" 2026-09-15; host: macOS-27.2.1-arm64-arm-64bit-Mach-O.

The actual-policy trace has loss 1, reconnect, loss 2, then timer 1 requests cleanup while timer 2 is still pending. The Java test `java/partition-timer-epoch.patch` reproduces this ordering in the isolated TaskExecutor test fixture.
