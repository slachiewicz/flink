# FLINK-39414 — partition retention model (initial cut)

This is a small executable model of the TaskExecutor partition cleanup decision around JobManager loss and reconnection. It is an exploratory protocol model, not a verification of Flink or a claim that FLINK-39414 is a production defect. FLINK-39414 tracks slow wall-clock tests; PR [#30388](https://github.com/apache/flink/pull/30388) makes its timer deterministic. The PR reports the intended test outcomes: release after the configured registration timeout when recovery is enabled and partitions are not retained; preserve partitions when a reconnecting JobMaster retains them before the cleanup timer; release without the recovery delay when batch recovery is disabled.

## Source correspondence

Production anchors were inspected in Apache Flink revision `ca17e52868e2da8995c9d7a2dcb942c083a28bc1`:

| Model concept | Java source | Abstraction |
|---|---|---|
| Recovery eligibility | `TaskExecutor.shouldRetainPartitionsOnJobManagerConnectionLost` | `RecoveryEnabled` represents batch recovery plus the supported shuffle implementation. |
| Disconnect and timer scheduling | `TaskExecutor.disconnectJobManagerConnection` | `Disconnect` sets the job cleanup marker; recovery mode arms a registration-timeout callback; non-recovery requests cleanup immediately. |
| Timer decision | callback inside `disconnectJobManagerConnection` | `FireCleanupTimer` checks whether the job is connected and whether `jobPartitionToCleanupSet` still contains the job. |
| Retain request | `TaskExecutor.getAndRetainPartitionWithMetrics` | `RetainPartitions` removes the cleanup marker while a connected job is in the recovery window. |
| Wait for task termination before physical release | `TaskExecutor.scheduleResultPartitionCleanup` | `ReleasePartitions` is enabled only after modeled task termination and a cleanup request. |
| Physical release | `TaskExecutorPartitionTrackerImpl.stopTrackingAndReleaseJobPartitionsFor` | `released` changes to the complete finite partition set. |
| Deterministic reference test | PR #30388 commit `0d1851ebfef115297bfa0ae69646c12ef9a83250`, `TaskExecutorPartitionLifecycleTest` | Uses `ManuallyTriggeredScheduledExecutorService` and runs the retain RPC through the TaskExecutor main thread. |

The source mapping is a method-level review aid. It is not a generated Java-to-TLA equivalence proof. The model was derived against the production revision above; the PR test commit is a separate proposed test revision.

## Contract and scope

- Two partitions, one job, one TaskExecutor, one JobMaster connection at a time.
- The TaskExecutor disconnect marker is true until a retain request clears it.
- `RetentionBeforeTimer` is a scenario selector: the retained run disables the timer until the retain request has occurred, and checks the `EventuallyRetained` witness. The no-retain run leaves the timer enabled and checks `CleanupRequestReached`. This prevents either branch from passing only because its trigger is unreachable.
- A recovery timer makes one cleanup decision. The model treats a fired timer as an irreversible cleanup request; it does not model cancellation or replacement of timers across multiple JobManager epochs.
- Physical release waits for task termination. The progress configuration assumes termination eventually completes and an enabled release callback is fairly scheduled. The safety configuration does not assume either.
- `RetainedPartitionsRemainAvailable` applies within this one recovery episode. Job completion, explicit release RPCs, multiple jobs, cluster partitions, shuffle-master behavior, task-produced partition registration, and later independent failures are omitted.
- Timer expiration is an event, not wall-clock time. No duration or deadline bound is proved.

## Checks

Run `make check CASE=FLINK-39414` for the three intended policies and the negative-control timer mutation. The mutation disables the cleanup-marker check; TLC must produce a trace where the retain request succeeds but the timer still requests cleanup. A passing normal configuration is evidence only for two partitions and these assumptions.

See [REVIEW.md](REVIEW.md) for the adversarial review of atomicity, fairness, reachability, and known blind spots. It is not an independent review.

The current model assumes retention arrives before the timer's cleanup decision. A real request that reaches the TaskExecutor after the timer callback has already removed the cleanup-future collection may be too late; the model makes that cutoff explicit rather than claiming retention safety after timeout. The next implementation experiment should explore a stale timer from one disconnection firing after a later reconnect/disconnect epoch and compare the result with the main-thread scheduling order in `TaskExecutor`.
