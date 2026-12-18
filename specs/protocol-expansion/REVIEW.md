# Adversarial review

## Scope

A fresh-context, read-only review examined the prior findings in `AttemptFencing`, `RegionalRestart`, and `AdaptiveRescaleFencing` after the model changes. The reviewer did not rerun TLC or inspect every source mapping and raw trace. The author reran all 16 cases with local and stock TLC and compared result/state-count parity after those changes.

## Findings and disposition

| Severity | Finding | Disposition |
|---|---|---|
| High | Adaptive callback mutation did not isolate the leader-term guard. | Added handoff configurations with only the leader-term or state-identity guard enabled. Both verify for the forced handoff schedule. A separate same-leader rescale config and no-state-fence mutant detect the state identity check's role when the leader term is unchanged. The result shows these guards each suffice in these bounded sequences, not that both are necessary for all schedules. |
| High | Regional liveness claims were not selected by the normal config. | `restart-closure.cfg` now selects `ProgressSpec` and checks `FullClosureReachable` and `RecoveryProgress`; the resulting local and stock run verifies. |
| Medium | Attempt replacement relied on an independent scheduler-recognition route. | The model separates local failure from scheduler recognition and labels the route as an explicit assumption. It does not claim that route exists in the FLINK-40078 race. Attempt-registration fencing is an abstraction of execution lookup by attempt ID, not a Java-level equivalence proof. |

## Review conclusion

The cited prior findings are addressed at the model/report level. This targeted review is not a full semantic audit of all five models or all pinned source mappings. The TLA+ results establish bounded behavior only under the documented transition and fairness assumptions; they do not prove Flink implementation correctness.
