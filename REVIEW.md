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

## Follow-up on revised model and Java replay

The revisions supersede parts of the initial findings. Snapshot now selects a wait while all modeled events are outstanding. Recover creates a running successor and the stale mutation acts on a delayed callback. PublishedCause now selects the event being handled. The parser now reads final counts. Partial snapshots, successor traffic and actual attempt routing remain outside these checks.

In reports/java.log each of 6, f, candidate and ordered passed nine tests. The injected replay pauses after FAILED while getFailureCause() is null, then again inside cleanup. The fork suppressed escalation at both pauses. The propagation patch forwarded the application cause only at the second pause. The ordered patch forwarded it at both. Replay.check asserts the captured cause, exceptional caller result and outcome of the previously captured checkpoint wait. SubtaskAccess is mocked as running, RPC completion is injected locally and the final task update is observed at a mock. Scheduler acceptance, transport and recovery remain untested.

- **High severity, medium confidence.** Both patches construct SerializedThrowable synchronously during event delivery. Throwable serialization can run user code or wait on a lock held by the failing thread. In the ordered variant this can overlap the task thread traversing the same cause. The probe allows the second traversal to proceed. It does not test blocking serialization. Any progress claim assumes this operation terminates.
- **Medium severity, high confidence.** The ordered patch serializes FAILED writers. A reader observing FAILED via volatile executionState sees the preceding eventFailure write through the successful CAS. A competing nonfailure transition can win and leave an unused reference, but the FAILED guard prevents reading it and a subsequent FAILED writer replaces it. The replay has one failure writer. Test competing distinct causes and cancellation before extrapolating to arbitrary schedules.
- **Medium severity, high confidence.** The ordered field holds the raw transition argument. Task.java:1128–1156 skips recording null causes and causes containing CancelTaskException. Restrict cause equivalence to ordinary non-null failures. The ordered experiment does not make getFailureCause() atomic with FAILED.

## Final assessment

The additional DefaultScheduler test passed for all four variants in both logs. With restart disabled, the injected early rejection followed by a synthetic late report left event loss as the job failure for base and candidate. The fork waited for the report. Ordered recorded the application failure immediately. This extends the mock evidence to scheduler handling under controlled delivery.

- **High severity, high confidence.** The restart-enabled replay checks the original attempt only. It skips the final job cause assertion and never checks deployment of a successor or delivery to it. Successful recovery and preservation across restart remain unverified.
- **Medium severity, high confidence.** ORDERED assumes both bare and known rejections convey the application cause. Cause passes at one event and the strip control masks a bare rejection. This checks the consequence of publication ordering. The Java competing failure arrives after FAILED is visible, so neither exercise establishes which writer wins a simultaneous race.

## Correction after replacement replay

**High confidence.** The revised restart test supersedes the earlier original-attempt-only finding. All four variants deployed a distinct replacement. The harness advanced it to RUNNING and verified that it stayed there after a stale task update and an attempted late RPC completion. The old event was already exceptional and delayed.completeExceptionally returned false. ExecutionSubtaskAccess registers the RPC future and fails outstanding futures on terminal state. Its running check and failover target also refer to the original execution.

The stale mutation trace (states 7–11, Send → Detect → Recover → Deliver → Handle) is a model artifact for this path. It lets an outstanding RPC first resolve after recovery and then directs failure to the successor. The Java replay demonstrates rejection of duplicate completion. It does not exercise a previously queued callback running after replacement or establish full-job recovery.

## Final fresh-context review follow-up

A second reviewer with fresh context read the spec, raw logs, manifests, mapping and Java replay and tried to disprove the conclusions. It verified all 55 manifest rows against the raw logs, confirmed the masking and suppression traces reach their target states, and confirmed the suppression stutter is genuine rather than fairness-masked. No High-severity finding disproved the central claim. The remaining findings narrow how results may be worded; the spec and properties were not changed.

- Unbounded phase-1 stutter over-approximates the Java `findThrowable` + log window; the replay widens it with a synthetic latch. Treat the delay as an over-approximation exposing the window (spec lines 11–12).
- `Recover` is a flag flip with no successor-owned event slots; claim only a distinct attempt ID with fenced callbacks in the replay (spec lines 50, 53, 79).
- `Recognition` accepts any `~Live`, so an independent detector would satisfy it. Scope the reported runs to `Faults = FALSE` (spec line 83).
- `PublishedCause` covers `known → required` only, not bare-rejection masking; read it with `Cause` (spec line 77).
- `stock/reports/all.md` leaves `DEFERRED_FAILOVER-Progress---1-110` inconclusive after disk exhaustion; `stock/reports/retry.log` completes it with 2687 generated, 1066 distinct, depth 16.
- Headline numbers use the local FPSet substitution (`local.py`); stock TLC was repeated separately with a matching spec hash and counts.
