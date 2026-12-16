# Independent review of FLINK-40078

Compared base 60d21c28 with fork ff24968a and inspected TLC traces. The fork checks for FAILED after the tolerance check. The missing-task path in base TaskExecutor.java:1445 supplies only a message. The distinction between explicit failure and missing task matters.

The raw SUPPRESS_FAILED-Recognition---1-000.log shows an event sent before failure, rejected before publication and handled after publication. The run stutters at phase 3 with the scheduler running. Finish has no fairness obligation in this configuration. This witnesses loss of the gateway fallback conditional on stalled cleanup and no independent detection. It gives no frequency estimate. PROPAGATE_CAUSE-Cause---1-000.log independently reaches masking at phase 1 before publication.

## Findings

- **High severity, high confidence.** Checkpoint assumes all events are already covered. IncompleteFuturesTracker.java:44,61 skips completed futures and removes them on completion. OperatorCoordinatorHolder.java:368 snapshots outstanding futures. A failure processed before that snapshot can escape that particular wait. Scope the result to checkpoints already waiting and test both snapshot orders. The fork's callback return leaves the caller's future exceptional.
- **High severity, high confidence.** Recover increments a counter while the scheduler stays terminal. Stale directly writes a forbidden third attempt. There is no live successor that can receive an old callback. Checking attempt bounds cannot establish isolation. Model callback ownership and a running successor before claiming restart safety.
- **Medium severity, high confidence.** PublishedCause checks any next transition while a known rejection is pending. With two requests, handling an older bare rejection first can violate it even if the known rejection would propagate correctly. The single-event result only covers that bound. Bind the property to the handled event.
- **Medium severity, high confidence.** Progress permits an event to stay idle and does not require scheduler recognition. Strong fairness changes only event processing. The clean control adds fairness to Finish and detection is abstract. These checks cannot establish eventual reporting by Java.
- **Medium severity, high confidence, initial run.** ORIGINAL-Progress---1-110.log has a localized progress count of 1.357 and a final count of 1357. The initial parser reported 357 generated against 576 distinct. Use final totals and check generated ≥ distinct. This affects reporting only.

The local FPSet superclass substitution changes the tool binary. Recheck decisive traces with stock TLC where RMI export works. Model mutations test property sensitivity. They do not establish Java equivalence.
