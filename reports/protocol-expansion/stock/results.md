# Bounded protocol expansion results

Expected counterexamples are negative controls. These results cover finite abstract models only.

| Run | Expected | Actual | States generated / distinct | Depth | Seconds | Raw output |
|---|---|---|---:|---:|---:|---|
| `checkpoint-abort` | verified | verified | 46 / 40 | 7 | 0.674 | `reports/protocol-expansion/stock/checkpoint-abort.log` |
| `checkpoint-witness` | counterexample | counterexample | 15 / 14 | 5 | 0.648 | `reports/protocol-expansion/stock/checkpoint-witness.log` |
| `checkpoint-abort-mutant` | counterexample | counterexample | 39 / 27 | 7 | 0.661 | `reports/protocol-expansion/stock/checkpoint-abort-mutant.log` |
| `attempt-fencing` | verified | verified | 8 / 7 | 6 | 0.719 | `reports/protocol-expansion/stock/attempt-fencing.log` |
| `attempt-witness` | counterexample | counterexample | 5 / 5 | 5 | 0.667 | `reports/protocol-expansion/stock/attempt-witness.log` |
| `attempt-fencing-mutant` | counterexample | counterexample | 5 / 5 | 5 | 0.655 | `reports/protocol-expansion/stock/attempt-fencing-mutant.log` |
| `regional-restart` | verified | verified | 22 / 11 | 10 | 0.68 | `reports/protocol-expansion/stock/regional-restart.log` |
| `regional-restart-mutant` | counterexample | counterexample | 13 / 9 | 7 | 0.679 | `reports/protocol-expansion/stock/regional-restart-mutant.log` |
| `adaptive-fencing` | verified | verified | 6 / 6 | 6 | 0.681 | `reports/protocol-expansion/stock/adaptive-fencing.log` |
| `adaptive-leader-fence-only` | verified | verified | 6 / 6 | 6 | 0.666 | `reports/protocol-expansion/stock/adaptive-leader-fence-only.log` |
| `adaptive-state-fence-only` | verified | verified | 6 / 6 | 6 | 0.669 | `reports/protocol-expansion/stock/adaptive-state-fence-only.log` |
| `adaptive-rescale-state` | verified | verified | 4 / 4 | 4 | 0.667 | `reports/protocol-expansion/stock/adaptive-rescale-state.log` |
| `adaptive-rescale-mutant` | counterexample | counterexample | 4 / 4 | 4 | 0.657 | `reports/protocol-expansion/stock/adaptive-rescale-mutant.log` |
| `adaptive-fencing-mutant` | counterexample | counterexample | 6 / 6 | 6 | 0.663 | `reports/protocol-expansion/stock/adaptive-fencing-mutant.log` |
| `partition-current` | counterexample | counterexample | 11 / 9 | 5 | 0.656 | `reports/protocol-expansion/stock/partition-current.log` |
| `partition-fenced` | verified | verified | 44 / 26 | 9 | 0.697 | `reports/protocol-expansion/stock/partition-fenced.log` |
