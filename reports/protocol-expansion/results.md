# Bounded protocol expansion results

Expected counterexamples are negative controls. These results cover finite abstract models only.

| Run | Expected | Actual | States generated / distinct | Depth | Seconds | Raw output |
|---|---|---|---:|---:|---:|---|
| `checkpoint-abort` | verified | verified | 46 / 40 | 7 | 0.322 | `reports/protocol-expansion/checkpoint-abort.log` |
| `checkpoint-witness` | counterexample | counterexample | 15 / 14 | 5 | 0.301 | `reports/protocol-expansion/checkpoint-witness.log` |
| `checkpoint-abort-mutant` | counterexample | counterexample | 39 / 27 | 7 | 0.307 | `reports/protocol-expansion/checkpoint-abort-mutant.log` |
| `attempt-fencing` | verified | verified | 8 / 7 | 6 | 0.314 | `reports/protocol-expansion/attempt-fencing.log` |
| `attempt-witness` | counterexample | counterexample | 5 / 5 | 5 | 0.308 | `reports/protocol-expansion/attempt-witness.log` |
| `attempt-fencing-mutant` | counterexample | counterexample | 5 / 5 | 5 | 0.308 | `reports/protocol-expansion/attempt-fencing-mutant.log` |
| `regional-restart` | verified | verified | 22 / 11 | 10 | 0.319 | `reports/protocol-expansion/regional-restart.log` |
| `regional-restart-mutant` | counterexample | counterexample | 13 / 9 | 7 | 0.315 | `reports/protocol-expansion/regional-restart-mutant.log` |
| `adaptive-fencing` | verified | verified | 6 / 6 | 6 | 0.321 | `reports/protocol-expansion/adaptive-fencing.log` |
| `adaptive-leader-fence-only` | verified | verified | 6 / 6 | 6 | 0.313 | `reports/protocol-expansion/adaptive-leader-fence-only.log` |
| `adaptive-state-fence-only` | verified | verified | 6 / 6 | 6 | 0.317 | `reports/protocol-expansion/adaptive-state-fence-only.log` |
| `adaptive-rescale-state` | verified | verified | 4 / 4 | 4 | 0.311 | `reports/protocol-expansion/adaptive-rescale-state.log` |
| `adaptive-rescale-mutant` | counterexample | counterexample | 4 / 4 | 4 | 0.302 | `reports/protocol-expansion/adaptive-rescale-mutant.log` |
| `adaptive-fencing-mutant` | counterexample | counterexample | 6 / 6 | 6 | 0.309 | `reports/protocol-expansion/adaptive-fencing-mutant.log` |
| `partition-current` | counterexample | counterexample | 11 / 9 | 5 | 0.313 | `reports/protocol-expansion/partition-current.log` |
| `partition-fenced` | verified | verified | 44 / 26 | 9 | 0.345 | `reports/protocol-expansion/partition-fenced.log` |
