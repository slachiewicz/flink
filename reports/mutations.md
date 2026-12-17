# FLINK-40078 bounded checks

See README for assumptions, Java evidence and limitations. Full constants and revisions in sibling JSON.

Run | Expected | Actual | Generated | Distinct | Depth | Seconds
---|---|---|---|---|---|---
[mutations-ORIGINAL-Recognition-ignore-1-000](mutations-ORIGINAL-Recognition-ignore-1-000.log) | counterexample | counterexample | 325 | 164 | 14 | 0.621
[mutations-ORIGINAL-Safe-unknown-1-010](mutations-ORIGINAL-Safe-unknown-1-010.log) | counterexample | counterexample | 194 | 111 | 9 | 0.45
[mutations-ORIGINAL-Safe-ack-1-010](mutations-ORIGINAL-Safe-ack-1-010.log) | counterexample | counterexample | 35 | 26 | 5 | 0.353
[mutations-ORIGINAL-Safe-cp-1-010](mutations-ORIGINAL-Safe-cp-1-010.log) | counterexample | counterexample | 37 | 27 | 5 | 0.453
[mutations-ORIGINAL-Safe-early-1-010](mutations-ORIGINAL-Safe-early-1-010.log) | counterexample | counterexample | 22 | 18 | 5 | 0.386
[mutations-ORIGINAL-Safe-stale-1-010](mutations-ORIGINAL-Safe-stale-1-010.log) | counterexample | counterexample | 302 | 155 | 11 | 0.553
[mutations-ORDERED-Cause-strip-1-000](mutations-ORDERED-Cause-strip-1-000.log) | counterexample | counterexample | 27 | 20 | 5 | 0.382
[mutations-PROPAGATE_CAUSE-PublishedCause-strip-1-000](mutations-PROPAGATE_CAUSE-PublishedCause-strip-1-000.log) | counterexample | counterexample | 42 | 29 | 6 | 0.399
[mutations-DEFERRED_FAILOVER-Recognition-noTimer-1-000](mutations-DEFERRED_FAILOVER-Recognition-noTimer-1-000.log) | counterexample | counterexample | 330 | 179 | 14 | 0.43
[mutations-SUPPRESS_FAILED-Recognition-clean-1-000](mutations-SUPPRESS_FAILED-Recognition-clean-1-000.log) | verified | verified | 320 | 167 | 14 | 0.461
[mutations-SUPPRESS_FAILED-Recognition-strong-1-000](mutations-SUPPRESS_FAILED-Recognition-strong-1-000.log) | counterexample | counterexample | 320 | 167 | 14 | 0.418
[mutations-ORIGINAL-Progress-unfair-1-000](mutations-ORIGINAL-Progress-unfair-1-000.log) | counterexample | counterexample | 315 | 170 | 14 | 0.437
[mutations-PROPAGATE_CAUSE-Cause-late-1-000](mutations-PROPAGATE_CAUSE-Cause-late-1-000.log) | verified | verified | 195 | 114 | 14 | 0.376
