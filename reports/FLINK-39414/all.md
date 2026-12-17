# FLINK-39414 TLC run report

Bounded protocol evidence only; this does not establish semantic equivalence with Flink or verify Flink as a whole.

| Configuration | Expected | Result | States / distinct | Depth | Seconds | Raw output |
|---|---|---|---:|---:|---:|---|
| `recovery-retain.cfg` | complete exploration; all configured properties hold | verified | 14 / 10 | 6 | 0.346 | `reports/FLINK-39414/recovery-retain.log` |
| `recovery-no-retain.cfg` | complete exploration; all configured properties hold | verified | 19 / 12 | 6 | 0.318 | `reports/FLINK-39414/recovery-no-retain.log` |
| `no-recovery.cfg` | complete exploration; all configured properties hold | verified | 11 / 8 | 5 | 0.304 | `reports/FLINK-39414/no-recovery.log` |
| `mutant-early-release.cfg` | counterexample: RetainedPartitionsRemainAvailable | expected-counterexample | 15 / 11 | 7 | 0.301 | `reports/FLINK-39414/mutant-early-release.log` |

Model SHA-256: `d86219216e319b5932c0a65441191c7dbc16f8ac6329b73ac4190e7432d2a069`
Tool: TLC 2.19 (pinned tla2tools.jar); Java: openjdk version "27" 2026-09-15; host: macOS-27.2.1-arm64-arm-64bit-Mach-O; workers: 1; heap: 512 MiB.

Assumptions: one job, one TaskExecutor, one JobManager recovery episode and two partitions. Timer events abstract configured timeouts. Liveness assumes weak fairness of disconnect, reconnect, the enabled retain action, timer, task termination and release. A timer does not run before the retain action in the retained scenario; the no-retain scenario checks that cleanup is actually requested. The negative control intentionally ignores the cleanup marker and must violate `RetainedPartitionsRemainAvailable`.

See `specs/partition-lifecycle/README.md` for source anchors, abstraction limits and the distinction between the Jira test-stability issue and a production correctness defect.
