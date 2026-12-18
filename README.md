# Flink runtime protocol lab

[Final report](FINAL-REPORT.md) · [Next steps](NEXT.md) · [Standalone test](java/assignee-test.patch) · [Coverage review](TEST-REVIEW.md) · [CI investigation](CI-NOTES.md)

Independent local research. The central race is which failure reaches the scheduler first. Withholding cleanup does not require withholding heartbeats.

[Full TLC matrix](reports/all.md) · [Manifest](reports/all.json) · [Java without restart](reports/java.log) · [With restart](reports/restart.log) · [Independent review](REVIEW.md) · [Source index](source-mapping.json) · [Journal and roadmap](JOURNAL.md)

## Reproduce

Run from this directory. Executable cases are FLINK-40078 and the initial bounded FLINK-39414 partition-retention model. Use a JDK, Python 3.10+, Git, curl, shasum and Make on macOS or Linux. Tested versions are recorded in the journal and JSON. No build changes to Flink.

```sh
make bootstrap
# Only on hosts forbidding local RMI listeners, as here
make local
make validate
make check CASE=FLINK-40078
make check CASE=FLINK-39414
make check-all
make mutations CASE=FLINK-40078
make report CASE=FLINK-39414
make stock
make check CASE=PROTOCOLS
make protocol-stock-check
make report
# Switch PATH to JDK 17 for the Java runs
make java
RESTART=true make java
bash java/mutation.sh
bash java/standalone.sh
```

FLINK-39414 raw TLC output and machine-readable run manifests are written beneath `reports/FLINK-39414/`. The retained, unretained, no-recovery and mutant outcomes are described in `specs/partition-lifecycle/README.md`.

The five additional bounded protocol probes run with `make check CASE=PROTOCOLS`; `make protocol-stock-check` repeats the same 16 normal, witness and mutation configurations using the unmodified TLC JAR. Scope and source mappings are in `specs/protocol-expansion/README.md`, with raw and structured results in `reports/protocol-expansion/`.

Bootstrap checks the [official release](https://github.com/tlaplus/tlaplus/releases/tag/v1.7.4) against an [independent checksum](https://github.com/libersoft-org/libersystem/blob/main/toolchain.lock). The JAR reports TLC 2.19. The main matrix uses local.py, which substitutes Object for UnicastRemoteObject in one FPSet class under .build; this modified local runtime is single-process only and its class hash is in the JSON. `make stock` runs the same matrix with the unmodified JAR via stock/run.py and writes stock/reports; it completed with no inconclusive rows on this host after the model revision. Both manifests record their runtime explicitly. stock/reports/retry.log is retained from the earlier spec revision. CI is prepared for stock execution and has not run. Current [TLC documentation](https://github.com/tlaplus/tlaplus/blob/master/general/docs/current-tools.md) describes JSON dumpTrace. The pinned help advertises state dumps without that switch. Keep raw state traces, extract summary metrics only.

sources.py fetches missing files from the fork at pinned SHAs, checks full file digests and line anchors. Run python3 sources.py --remote to require remote availability. Cache-only validation establishes local identity. Neither proves semantic correspondence. The Java script compiles both pinned Task and gateway versions with selected matching support sources and Maven Central dependencies (Flink 2.2.1 test infrastructure). java/classpath.lock records hashes from the local Maven cache. Missing jars are downloaded into .build. This is an isolated source overlay, not a full reactor build. A savepoint helper outside the selected tests uses the older API name in this overlay. The script inserts java/fragment and java/scheduler into temporary test sources, uses separate class directories, and applies patches only inside a disposable copy. No existing checkout or branch is written. Remote bootstrap and Linux remain untested here.

## Results and interpretation

| Policy | Explicit FAILED rejection preserves cause | Required rejection eventually recognized | Implementation evidence |
|---|---|---|---|
| ORIGINAL | fails | yes | event loss wins despite late report |
| SUPPRESS_FAILED | yes | fails | no gateway escalation while held, report restores application cause |
| PROPAGATE_CAUSE | fails before publication | yes | early rejection loses cause, cleanup rejection carries it |
| DEFERRED_FAILOVER | timer can win | yes | abstract only |
| ORDERED | yes | yes | experimental publication before FAILED, ordinary serializable error |

These are single-event finite checks under the assumptions below. Recognition concerns the original attempt. It says nothing about freeing a blocked slot. The two-event runs check Safe separately. No policy guarantees unconditional detection when there is no informative rejection. A missing task, transport error or reconciliation failure can still win. See the [general counterexample](reports/ORIGINAL-General---1-000.log).

### Java evidence

The [base](https://github.com/slachiewicz/flink/tree/60d21c286de62ac4e5d3ed05dcdc323982dcfe8e) and [branch head](https://github.com/slachiewicz/flink/commit/ff24968ae2ea141ee7bf950e5c31911a81207141) differ in the state carried by TaskNotRunningException and the gateway's FAILED guard. See [issue](https://issues.apache.org/jira/browse/FLINK-40078) and [linked PR](https://github.com/apache/flink/pull/30384).

1. Task.restoreAndInvoke fails. transitionStateOnFailure calls transitionState. Its CAS publishes volatile FAILED before ExceptionUtils traverses the throwable and failureCause is assigned. doRun closes postFailureCleanUpRegistry before releaseResources and notifyFinalState.
2. TaskExecutor.sendOperatorEventToTask looks up the attempt. Missing entries produce a message-only exception. Registered Task.deliverOperatorEvent rejects FAILED. The fork uses the captured state. PekkoRpcActor.handleRpcInvocation calls promise.failure on exceptional completion. Preserving the exception type across remote serialization is an assumption. Java replay injects that actual rejection into a local RPC future.
3. SubtaskGatewayImpl.sendEvent checks readiness and handles completion on the main executor. ExecutionSubtaskAccess.isStillRunning checks RUNNING or INITIALIZING on the bound attempt. Both versions skip failover for tolerant TaskNotRunningException. The fork additionally skips explicit FAILED. The caller still fails. A separate handled future feeds IncompleteFuturesTracker. OperatorCoordinatorHolder.completeCheckpointOnceEventsAreDone snapshots pending futures. Only a wait already covering the failed required event must abort.
4. ExecutionSubtaskAccess.triggerTaskFailover calls Execution.fail then processFail and DefaultExecutionGraph.notifySchedulerNgAboutInternalTaskFailure. DefaultScheduler.handleTaskFailure records and evaluates restart. Separately TaskManagerActionsImpl queues terminal unregisterTaskAndNotifyFinalState. Removal precedes JobMaster.updateTaskExecutionState. SchedulerBase routes updates into the graph. AdaptiveScheduler delegates to its current graph-bearing state and was not replayed.
5. On RPC failure TaskExecutor attempts failTask after removal. Heartbeat retrievePayload enumerates slot table payloads by ID. DefaultExecutionDeploymentReconciler flags missing non-pending deployments. JobMaster.onMissingDeploymentsOf reports a distinct failure. Registered blocked tasks can remain visible. Disconnect and timeout are independent detection routes. A deterministic focused TaskExecutor test (`java/heartbeat-liveness.patch`) holds cleanup and confirms the still-registered failed attempt appears in an actual TaskExecutor heartbeat payload, with no terminal update yet. The fixture uses a fake JobMaster gateway. Existing `JobMasterExecutionDeploymentReconciliationTest` tests pass separately and show a matching reported execution is not considered missing, but the TaskExecutor payload is not fed through a real JobMaster in the same fixture and scheduler liveness under this state remains unverified.

[Masking](reports/ORIGINAL-Cause---1-000.log) starts running, registered, idle. TaskFails changes phase to 1, Send marks sent, Deliver captures bare, Handle sets mask. [Simple propagation](reports/PROPAGATE_CAUSE-Cause---1-000.log) has the same gap. [Deferred](reports/DEFERRED_FAILOVER-Cause---1-000.log) sets a timer instead and Expire sets mask. [Suppression](reports/SUPPRESS_FAILED-Recognition---1-000.log) reaches cleanup with a required rejected event, aborts the captured checkpoint and stutters with jm running. These are feasible local orderings. The indefinite suffix is a hypothesis. The timer is a design limitation. General is a deliberately excessive requirement.

```mermaid
sequenceDiagram
    participant T as Task
    participant G as Gateway
    participant S as Scheduler
    T->>T: CAS FAILED
    G->>T: Deliver required event
    T-->>G: Reject before publication
    G->>S: Original requests event-loss failover
    T->>T: Publish cause and finish cleanup
    T-->>S: Late FAILED update after removal
```

The Probe throwable gates getCause after the real CAS. A losing external failure is injected there. A second latch gates cleanUp. Timeouts bound the test only. The first stage verifies state, missing publication, caller future, captured checkpoint wait, unknown task, tolerant behavior and delayed terminal action. The second stage replays the early exception in a separately deployed DefaultScheduler using its manual executor and a delayed synthetic final update with the matching scheduler ID. The job failure chain after that update is checked with restart disabled. With restart enabled the fixture drives a distinct successor to RUNNING and checks a stale update and attempted duplicate RPC completion. ExecutionSubtaskAccess already failed the pending event on termination. The stale mutation is a conservative model artifact for this path. These stages isolate the race without simulating an entire cluster. Existing TaskTest cleanup and SubtaskGatewayImplTest tolerance tests cover portions. OperatorCoordinatorSchedulerTest.taskTaskManagerFailuresAreReportedBack checks a failed future without this cause ordering.

**Do not ship these patches as-is.** java/propagate.patch is the simple candidate. Layer java/ordered.patch on top. A private writer lock serializes FAILED contenders. A winning volatile CAS publishes eventFailure to readers seeing FAILED. A losing transition can retain an unused reference. This does not change getFailureCause publication. Both patches serialize user throwables on the event path. User code may block, serialization may fail or exceed RPC limits, and cancellation causes need separate treatment. Explore preparing bounded diagnostic information off the RPC thread before adopting any design. No claim of full Flink verification.

## Model contract

One task thread, one TM endpoint, one coordinator and scheduler. Phase 0 running, 1 FAILED unpublished, 2 published, 3 cleaning, 4 final action queued, 5 removed, 6 in flight, 7 delivered, 8 lost. Phase 3 may stutter forever. Weak fairness on Publish bounds the publication gap to finite interleavings; the real Java window is findThrowable plus logging, widened in the replay by a blocking user getCause. Event slots are independent requests with an owner attempt, initially 1. bare and known identify cause availability at rejection, even if the callback runs later. No FIFO guarantee across RPC and coordinator paths. Deliver abstracts immediate success while running. Timeout can beat delivery. An already captured response can be processed after disconnection. Detect merges timeout or a missing deployment heartbeat and can race an in-flight report, conservatively ignoring same-sender ordering. jm stores first recognition, and recognizedBy records whether event handling, detection, expiry or the report caused it. Before recovery, FenceOld moves pending attempt-1 events to a terminal state, so a delayed callback cannot reach a successor; Recover requires this fence unless the stale mutation disables it. Recover models one eligible running successor with no event submissions of its own. Duplicate network replies collapse under single-assignment futures. No successor traffic, task cancellation, checkpoint buffering, partial snapshot sets, multiple restart cycles, RPC serialization stalls or leadership changes.

Safe checks types, successor fencing, rejection vs acknowledgment, unknown-state escalation, tolerance, removal order and checkpoint consistency. Cause excludes only mask from an explicit FAILED response. PublishedCause checks a handled known response; PublishedCauseBare checks the same for a bare rejection, which PROPAGATE_CAUSE violates and ORDERED preserves. Publishes establishes that phase 1 cannot stutter forever, so arbitrary publication delay is not an infinite starvation. Recognition requires eventual scheduler recognition but does not attribute it: RecognitionByEvent is expected to fail because post-removal detection can win the race, and its traces witness that limitation. General removes the required-rejection condition. OldEventFenced and NoLate verify under normal restart and fail under the stale mutation, so a delayed attempt-1 callback cannot reach the successor. Progress checks submitted event termination, resolution or disconnect of pending reports and eligible restart with resources. No fairness on failure, send, successful cleanup, disconnection, checkpoint initiation or successful transport. Weak fairness covers publication, entering cleanup, queued steps, enabled detection, event processing, timer expiration, fence-before-restart, waiting checkpoint resolution and eligible restart. A timer models one expiry with eventual service, no wall-clock bound. Strong fairness on event processing alone cannot unblock cleanup. Deadlock diagnostics are disabled because passive states, terminal states and blocked execution admit stuttering. Temporal checks distinguish the undesired stalls. The transition graph is monotone except for stuttering. No standalone deadlock guarantee.

Negated No* invariants are witnesses, not bugs. NoGap, NoBlock, NoWaiting, NoPending, NoDrop, NoRecovery, NoAck, NoComplete and NoAbort exercise publication, cleanup, outstanding callbacks, report loss, replacement and both checkpoint outcomes. NoLate now verifies under normal restart because old events are fenced; it remains a witness under the stale mutation. Logs and configs share stems. Numeric suffix encodes event count then faults, restart and tolerance. Exit 12 or 13 is accepted only with the configured violation and trace evidence. Incomplete searches never count as proofs.

### Controls

See [mutation matrix](reports/mutations.md) and [stock matrix](stock/reports/all.md). strip removes propagation, ignore drops escalation, unknown skips missing state, ack fabricates success, cp commits a failed wait, early reports before removal, stale un-fences old callbacks and lets them reach a successor, and noTimer disables fallback. Each must produce a violation. unfair permits pending futures to stutter. strong retains the suppression stall. clean and late are assumption changes that hide the stall or publication race. They demonstrate false reassurance. The [Java negative control](reports/java-mutation.log) removes ordered publication while requiring ordered behavior. Both the gateway and scheduler must reject it.
