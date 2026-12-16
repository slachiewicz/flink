# FLINK-40078 bounded checks

See README for assumptions, Java evidence and limitations. Full constants and revisions in sibling JSON.

Run | Expected | Actual | Generated | Distinct | Depth | Seconds
---|---|---|---|---|---|---
[fast-ORIGINAL-Cause---1-000](fast-ORIGINAL-Cause---1-000.log) | counterexample | counterexample | 27 | 20 | 5 | 0.879
[fast-ORIGINAL-Safe---1-000](fast-ORIGINAL-Safe---1-000.log) | verified | verified | 306 | 161 | 14 | 0.925
[fast-SUPPRESS_FAILED-Cause---1-000](fast-SUPPRESS_FAILED-Cause---1-000.log) | verified | verified | 311 | 158 | 14 | 0.925
[fast-SUPPRESS_FAILED-Safe---1-000](fast-SUPPRESS_FAILED-Safe---1-000.log) | verified | verified | 311 | 158 | 14 | 0.889
[fast-PROPAGATE_CAUSE-Cause---1-000](fast-PROPAGATE_CAUSE-Cause---1-000.log) | counterexample | counterexample | 27 | 20 | 5 | 0.819
[fast-PROPAGATE_CAUSE-Safe---1-000](fast-PROPAGATE_CAUSE-Safe---1-000.log) | verified | verified | 326 | 176 | 14 | 0.973
[fast-DEFERRED_FAILOVER-Cause---1-000](fast-DEFERRED_FAILOVER-Cause---1-000.log) | counterexample | counterexample | 49 | 33 | 6 | 0.835
[fast-DEFERRED_FAILOVER-Safe---1-000](fast-DEFERRED_FAILOVER-Safe---1-000.log) | verified | verified | 364 | 191 | 14 | 0.837
[fast-ORDERED-Cause---1-000](fast-ORDERED-Cause---1-000.log) | verified | verified | 305 | 158 | 14 | 0.894
[fast-ORDERED-Safe---1-000](fast-ORDERED-Safe---1-000.log) | verified | verified | 305 | 158 | 14 | 0.898
