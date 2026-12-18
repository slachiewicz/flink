# Bounded protocol probes

## Claim

For each listed finite protocol model, every behavior explored by TLC satisfies the configured safety properties and, where checked, the configured temporal properties under the explicit weak-fairness assumptions. The trusted base is TLA+ 2.19, TLC, each TLA module/configuration, and the hand-written correspondence notes. This does not prove Apache Flink Java code correct or semantically equivalent to these models.

## Candidate protocols

| Target | Model | Source correspondence | Main checked claim | Deliberate limit |
|---|---|---|---|---|
| Checkpoint abort and late acknowledgment | `../checkpointing/CheckpointAbortLateAck.tla` | `CheckpointCoordinator.receiveAcknowledgeMessage`, `abortPendingCheckpoint` | An acknowledgment arriving after abort cannot make the checkpoint complete. Late shared-state registration is represented when the message contains subtask state, because Java does this even when the pending checkpoint is absent. A fair timeout settles a pending checkpoint if acknowledgments never arrive. | One checkpoint, two tasks, one ack in flight. The late-state scenario sets `HasSubtaskState = TRUE`. No state handles, subsumption, savepoints, coordinator shutdown, or concurrent checkpoints. |
| Attempt fencing | `../task-lifecycle/AttemptFencing.tla` | `SchedulerBase.updateTaskExecutionState`, `ExecutionGraph.updateState` | A delayed failure response for a deregistered attempt cannot fail the live replacement. A separate independent failure of the replacement remains allowed. | Two attempts and one queued failure. Local failure, an assumed independent scheduler-recognition route, restart, and stale response are separate actions. The model does not prove that the independent route exists in the investigated FLINK-40078 race. |
| Partition recovery timers | `../partition-lifecycle/PartitionTimerEpochs.tla` | `TaskExecutor.disconnectJobManagerConnection`, its timer callback, `getAndRetainPartitionWithMetrics`, `scheduleResultPartitionCleanup` | Reproduces an older timer requesting cleanup after a later disconnect; checks the abstract fenced comparison. | Existing two-epoch model and Java ordering test. Whether each disconnect must reset the grace interval is still a contract question. |
| Regional failover closure | `../regional-failover/RegionalRestart.tla` | `RestartPipelinedRegionFailoverStrategy.getTasksNeedingRestart`, `getRegionsToRestart` | A missing input partition pulls its producer into the restart closure; consumer regions are included; a restarted consumer cannot precede recreated input. Fair restart actions reach recovery when resources and scheduling progress are available. | Three regions in a chain; one unavailable partition; no concurrent failures, cancellation, deployment failures, or resource scarcity. |
| Adaptive callback across rescale and leadership handoff | `../leadership-fencing/AdaptiveRescaleFencing.tla` | `AdaptiveScheduler.isState`, `runIfState`; `JobMaster.onStop`, `stopScheduling` | A callback executes only against the captured leader term and scheduler-state identity, and a pending callback is eventually resolved under weak fairness. Fence-only configurations show each guard suffices for the targeted handoff; a same-leader rescale-only mutant shows the state-identity check is needed when term is unchanged. | One callback and two leader terms. Service shutdown is abstracted as owner closure; it is not a model of RPC fencing, leader election, or the whole AdaptiveScheduler. State/term tokens are explicit abstractions of owner and state-object identity. |

## Assumptions and fairness

- Bounds are finite by construction: two checkpoint tasks, two execution attempts, three regions, two leader terms, and one callback/checkpoint.
- The checkpoint liveness check assumes the timeout action remains enabled and is weakly fair. It does not assume acknowledgments or RPCs succeed.
- Regional recovery liveness assumes each enabled region restart and the closure traversal eventually gets main-thread/resource service. Removing that assumption is expected to permit a stall; no claim is made during resource starvation.
- Callback liveness assumes the queued callback action gets a scheduler turn. It says the callback is resolved (run or dropped), not that rescaling succeeds.
- The partition model has no cleanup-completion fairness in its safety run. Its separate progress comparison states the assumptions in the case README.
- Deadlock checks are disabled because terminal protocol states intentionally have no outgoing non-stuttering action.

## Non-vacuity and negative controls

`scripts/check_protocol_expansion.py` runs TLC on the normal configurations and deliberate mutations. Reachability is checked with explicit negated-invariant witnesses for an abort followed by a late acknowledgment and a delayed old-attempt response after successor installation. Weak-fairness progress checks witness full regional closure and a callback dropped after leadership handoff. Mutations deliberately accept a late checkpoint acknowledgment, ignore attempt identity, schedule a consumer before its input exists, remove the state fence during same-leader rescaling, and remove both callback fences during handoff. Two handoff configurations disable one callback fence at a time; each verifies because the other fence is sufficient in that abstract sequence. The partition current-policy counterexample and fenced comparison are included from the existing case.

Expected counterexamples are success only if TLC reports the intended property violation and finishes with a trace. Parser errors, runtime failures, and timeouts are failures/inconclusive, never mutation detections.

## Source traceability and implementation evidence

The source anchors are appended to the root `source-mapping.json` at Flink revision `ca17e52868e2da8995c9d7a2dcb942c083a28bc1`. `sources.py` checks that the pinned source snapshots and method anchors still match; it does not establish semantic equivalence. The existing Java test suites that informed these probes include `CheckpointCoordinatorTest`, `DefaultSchedulerTest`, `RestartPipelinedRegionFailoverStrategyTest`, and `AdaptiveSchedulerTest`. No new Java tests or production patch are claimed for these four models in this increment.

The protocol set is small enough for both the local fast and stock-TLC runs. `make protocol-check` uses the project's local single-worker FPSet substitution; `make protocol-stock-check` repeats the same 16 configurations with the unmodified TLC JAR. Both save raw traces, tool/runtime details, model/configuration hashes, state counts, search depths and Markdown/JSON manifests. The handoff config deliberately forces `queue callback → rescale state transition → old leader stops → new leader starts → old callback fires`; weak fairness applies only to the listed enabled transitions. A separate config forces same-term rescale before the old callback to test state identity without leadership fencing.
