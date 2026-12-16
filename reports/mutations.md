# FLINK-40078 bounded checks

See README for assumptions, Java evidence and limitations. Full constants and revisions in sibling JSON.

Run | Expected | Actual | Generated | Distinct | Depth | Seconds
---|---|---|---|---|---|---
[mutations-ORIGINAL-Recognition-ignore-1-000](mutations-ORIGINAL-Recognition-ignore-1-000.log) | counterexample | counterexample | 325 | 164 | 14 | 0.963
[mutations-ORIGINAL-Safe-unknown-1-010](mutations-ORIGINAL-Safe-unknown-1-010.log) | counterexample | counterexample | 142 | 84 | 9 | 0.761
[mutations-ORIGINAL-Safe-ack-1-010](mutations-ORIGINAL-Safe-ack-1-010.log) | counterexample | counterexample | 27 | 20 | 5 | 0.758
[mutations-ORIGINAL-Safe-cp-1-010](mutations-ORIGINAL-Safe-cp-1-010.log) | counterexample | counterexample | 75 | 48 | 7 | 0.871
[mutations-ORIGINAL-Safe-early-1-010](mutations-ORIGINAL-Safe-early-1-010.log) | counterexample | counterexample | 18 | 15 | 5 | 0.776
[mutations-ORIGINAL-Safe-stale-1-010](mutations-ORIGINAL-Safe-stale-1-010.log) | counterexample | counterexample | 283 | 153 | 11 | 0.67
[mutations-ORDERED-Cause-strip-1-000](mutations-ORDERED-Cause-strip-1-000.log) | counterexample | counterexample | 27 | 20 | 5 | 0.641
[mutations-PROPAGATE_CAUSE-PublishedCause-strip-1-000](mutations-PROPAGATE_CAUSE-PublishedCause-strip-1-000.log) | counterexample | counterexample | 42 | 29 | 6 | 1.064
[mutations-DEFERRED_FAILOVER-Recognition-noTimer-1-000](mutations-DEFERRED_FAILOVER-Recognition-noTimer-1-000.log) | counterexample | counterexample | 321 | 170 | 14 | 0.757
[mutations-SUPPRESS_FAILED-Recognition-clean-1-000](mutations-SUPPRESS_FAILED-Recognition-clean-1-000.log) | verified | verified | 311 | 158 | 14 | 0.73
[mutations-SUPPRESS_FAILED-Recognition-strong-1-000](mutations-SUPPRESS_FAILED-Recognition-strong-1-000.log) | counterexample | counterexample | 311 | 158 | 14 | 0.681
[mutations-ORIGINAL-Progress-unfair-1-000](mutations-ORIGINAL-Progress-unfair-1-000.log) | counterexample | counterexample | 306 | 161 | 14 | 0.752
[mutations-PROPAGATE_CAUSE-Cause-late-1-000](mutations-PROPAGATE_CAUSE-Cause-late-1-000.log) | verified | verified | 185 | 102 | 14 | 0.625
