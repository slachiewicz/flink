# FLINK-40078 bounded checks

See README for assumptions, Java evidence and limitations. Full constants and revisions in sibling JSON.

Run | Expected | Actual | Generated | Distinct | Depth | Seconds
---|---|---|---|---|---|---
[fast-ORIGINAL-Cause---1-000](fast-ORIGINAL-Cause---1-000.log) | counterexample | counterexample | 27 | 20 | 5 | 0.283
[fast-ORIGINAL-Safe---1-000](fast-ORIGINAL-Safe---1-000.log) | verified | verified | 315 | 170 | 14 | 0.286
[fast-ORIGINAL-Publishes---1-000](fast-ORIGINAL-Publishes---1-000.log) | verified | verified | 315 | 170 | 14 | 0.331
[fast-SUPPRESS_FAILED-Cause---1-000](fast-SUPPRESS_FAILED-Cause---1-000.log) | verified | verified | 320 | 167 | 14 | 0.284
[fast-SUPPRESS_FAILED-Safe---1-000](fast-SUPPRESS_FAILED-Safe---1-000.log) | verified | verified | 320 | 167 | 14 | 0.282
[fast-SUPPRESS_FAILED-Publishes---1-000](fast-SUPPRESS_FAILED-Publishes---1-000.log) | verified | verified | 320 | 167 | 14 | 0.318
[fast-PROPAGATE_CAUSE-Cause---1-000](fast-PROPAGATE_CAUSE-Cause---1-000.log) | counterexample | counterexample | 27 | 20 | 5 | 0.276
[fast-PROPAGATE_CAUSE-Safe---1-000](fast-PROPAGATE_CAUSE-Safe---1-000.log) | verified | verified | 336 | 188 | 14 | 0.286
[fast-PROPAGATE_CAUSE-Publishes---1-000](fast-PROPAGATE_CAUSE-Publishes---1-000.log) | verified | verified | 336 | 188 | 14 | 0.324
[fast-DEFERRED_FAILOVER-Cause---1-000](fast-DEFERRED_FAILOVER-Cause---1-000.log) | counterexample | counterexample | 49 | 33 | 6 | 0.28
[fast-DEFERRED_FAILOVER-Safe---1-000](fast-DEFERRED_FAILOVER-Safe---1-000.log) | verified | verified | 373 | 200 | 14 | 0.319
[fast-DEFERRED_FAILOVER-Publishes---1-000](fast-DEFERRED_FAILOVER-Publishes---1-000.log) | verified | verified | 373 | 200 | 14 | 0.341
[fast-ORDERED-Cause---1-000](fast-ORDERED-Cause---1-000.log) | verified | verified | 315 | 170 | 14 | 0.289
[fast-ORDERED-Safe---1-000](fast-ORDERED-Safe---1-000.log) | verified | verified | 315 | 170 | 14 | 0.299
[fast-ORDERED-Publishes---1-000](fast-ORDERED-Publishes---1-000.log) | verified | verified | 315 | 170 | 14 | 0.31
