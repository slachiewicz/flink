# FLINK-39414 model adversarial review

This is the model author's adversarial review, not an independent-agent review. It checks the current spec, source anchors, TLC traces and configuration assumptions.

| Severity / confidence | Finding | Disposition |
|---|---|---|
| High / High | The first draft allowed a second disconnect after `retained` became true, then legitimately released partitions on that second loss. The invariant incorrectly treated retention as permanent. | Fixed by constraining this case to one disconnect episode (`disconnectSeen`) and documenting the bound. Multi-epoch behavior remains unverified. |
| Medium / High | In Java, once the timeout callback has called `scheduleResultPartitionCleanup`, a later `getAndRetainPartitionWithMetrics` can remove the cleanup marker but cannot cancel the already selected cleanup callback. | The model disables retention after `cleanupRequested`; it treats the timer's decision as the cutoff. The Java ordering around the async callback needs a deterministic test before extending the property. |
| Medium / High | Old timer callbacks may still exist across reconnection or later leader epochs. A one-timer model cannot establish that a previous registration window is reset or safely fenced. | Explicitly out of scope. Test with PR #30388's controllable scheduler before modeling multiple timer IDs and connection epochs. |
| Medium / High | `RequestedCleanupProgress` depends on task termination and callback service. | ProgressSpec explicitly assumes weak fairness of task termination and release. SafetySpec has no fairness. This is an environment assumption, not a production proof that termination always completes. |
| Low / High | Two partition identifiers do not create independent per-partition transitions because this Java path releases all tracked partitions for the job. | The set models bulk release identity only. Per-partition release, cluster partitions and shuffle-master ownership are omitted. |
| Low / High | The retained scenario config gates timer firing until retention, which is an ordering choice rather than a timing result. | Added `EventuallyRetained` and a mutation that checks the timer's cleanup-marker guard. The separate no-retain scenario checks `CleanupRequestReached`. No wall-clock claim is made. |

The normal TLC runs pass only within these explicit bounds. The mutant trace is relevant to the intended safety property but does not show that current Flink has the mutation. No production defect is confirmed by this model.
