# FLINK-40078 formal-verification proof of concept — final report

Status: **bounded formal proof of concept complete; focused JDK 17 and 21 Flink runtime validation expanded**. This is local research on an issue assigned to another contributor. The formal-verification repository baseline was pushed to the personal remote `slachiewicz/flink` on branch `review-fixes` at `faeb1f338ba1035e5e5016d6ff77910408839e70`; this report records a later local evidence update committed on the same branch. No upstream Apache Flink source branch, PR, issue, or schedule was changed. The current branch head is recorded by Git, while model evidence remains pinned to the audited Flink baseline and contributor head below. The pushed branch has no common Git ancestor with Flink `master`, so it is a separate research repository hosted under that remote. Formal-model results apply only to the stated finite bounds; they do not verify Flink.

## Evidence separation

| Layer | Artifact | What it establishes | What it does not establish |
|---|---|---|---|
| Abstract model | `OperatorEventFailure.tla`, `reports/all.json`, `reports/all.md`, `stock/reports/all.json` | Bounded safety/liveness outcomes for five policies and their negative controls | Java equivalence, real timing, cluster-level recovery |
| Source traceability | `source-mapping.json`, `sources.py` | Pinned-revision file/method anchors and SHA-256 identity | Semantic equivalence between Java and TLA+ |
| Implementation replay | `java/assignee-test.patch`, `java/standalone.sh`, `reports/java.log`, `reports/restart.log`, `reports/java-mutation.log`, `java/cleanup-delay.patch`, `java/heartbeat-liveness.patch`, `java/partition-timer-epoch.patch`, `reports/implementation/` | Deterministic ordering of real Task/gateway code; focused TaskExecutor heartbeat observation; separate real JobMaster reconciliation test; two-epoch partition timer ordering | Full reactor build, combined TaskExecutor→JobMaster reconciliation under held cleanup, real remote RPC, AdaptiveScheduler, slot reclamation |
| Independent review | `REVIEW.md`, `TEST-REVIEW.md` | Adversarial findings and their resolution/supersession | A claim that all unresolved concerns are fixed |

Pinned revisions: base `60d21c286de62ac4e5d3ed05dcdc323982dcfe8e`, branch head `ff24968ae2ea141ee7bf950e5c31911a81207141`. Pinned tool: `tla2tools.jar` SHA-256 `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88` (TLC 2.19). Full environment, per-run hashes, commands, counts and output references are in `reports/all.json` and `stock/reports/all.json`; these are the reproducibility manifests.

## Reproduction run in this session

Commands were run from the repository root. Observed outcomes:

- `make validate` → SANY parsed `OperatorEventFailure.tla`; 31 pinned source snapshots checked (29 for the initial case plus two partition-lifecycle implementation files).
- `make check` → exit 0; 15 fast runs, all `actual == expected`. `make check-all` → exit 0; 70 extended runs, all `actual == expected`.
- `make mutations` → exit 0; every run's `actual == expected`.
- `make stock` → exit 0; 70 stock-TLC runs, none inconclusive, all expected outcomes matched.
- `make java` (JDK `17.0.20-amzn`) → exit 0; 9 + 1 tests successful, 0 failed.
- `RESTART=true make java` → exit 0; 9 + 1 tests successful, 0 failed.
- `bash java/mutation.sh` → exit 0; "Both the gateway and scheduler detected missing early publication".
- `actionlint .github/workflows/model-check.yml` → exit 0; `zizmor` → no findings.

The model was revised during finalization to address the review findings (below), so reports were regenerated rather than restored.

Verified: `make check-all` (70 runs), `make mutations`, `make stock` (70 runs) → all expected outcomes matched.
Verified: `make java` and `RESTART=true make java` under JDK 17 → 9+1 tests pass per variant.

## Acceptance criteria

Each criterion is mapped to the artifact that carries the evidence, not restated as a duplicated summary.

1. **Spec parses and executes** — `make validate` (SANY), `reports/all.json` (70 executed runs). Stock-TLC runs in `stock/reports/all.json` (70 runs).
2. **Traceable to real Flink source** — `source-mapping.json` anchors; `sources.py --remote` checks digests against the pinned fork; README "Java evidence" call paths.
3. **Original and proposed policies compared** — `run.py` policy set in `reports/all.md` (ORIGINAL, SUPPRESS_FAILED, PROPAGATE_CAUSE, DEFERRED_FAILOVER, plus ORDERED).
4. **Historical failure reproduced or absence explained** — masking trace `reports/ORIGINAL-Cause---1-000.log`; deterministic replay `reports/java.log` and `reports/standalone-6.log` vs `reports/standalone-f.log`.
5. **Safety and liveness stated** — `Safe`, `Cause`, `PublishedCause` and `Recognition`, `General`, `Progress` in `OperatorEventFailure.tla`; semantics in README "Model contract".
6. **Fairness justified** — fairness block in `Spec`; justification and the deliberate absence of `WF(Finish)` in README "Model contract" and REVIEW.md.
7. **Liveness investigated without assuming cleanup** — `SUPPRESS_FAILED-Recognition---1-000.log` stalls with cleanup held; `clean`/`strong` controls in `reports/mutations.md`.
8. **Counterexamples validated against implementation** — classification in REVIEW.md; Java replay of the early rejection and delayed report in `java/Replay.java`.
9. **Negative controls demonstrate sensitivity** — `reports/mutations.md` (strip, ignore, unknown, ack, cp, early, stale, noTimer, unfair, strong, clean, late) and `reports/java-mutation.log`.
10. **Reproducible from documented commands** — README "Reproduce", `Makefile`, `reports/all.json` per-run `command` and `digest`.
11. **Limitations explicit** — README "Results and interpretation" / "Model contract", REVIEW.md, `NEXT.md`.
12. **Publication boundary** — the only push was the user-authorized personal branch `slachiewicz/flink:review-fixes`. No upstream Apache Flink repository or issue was changed. The checkout tracks that personal remote, so it is not accurate to say there are no remotes.

## Confirmed finding and unresolved conflict

The deterministic source-overlay replay reproduces a cause-masking race: when a required operator event is rejected after the task's `FAILED` CAS but before the application cause is published, the event-loss failover can become the recorded job failure, and a delayed final-state report does not overwrite it. The fork's `FAILED` guard preserves the application cause once the update arrives (`reports/standalone-f.log`). The abstract model admits scheduler stuttering with cleanup held and suppression enabled (`reports/SUPPRESS_FAILED-Recognition---1-000.log`). The TaskExecutor regression test confirms that under held cleanup the attempt remains registered and is included in the heartbeat deployment report, while terminal notification has not occurred (`java/heartbeat-liveness.patch`; raw run `reports/implementation/taskexecutor-suite-jdk17.log`). Separate real JobMaster reconciliation tests passed in the expanded suite, including a matching reported attempt (`reports/implementation/expanded-suite-jdk21.log`). They do not consume the TaskExecutor test's held-cleanup payload in the same fixture or prove an indefinite full-scheduler stall. No unconditional detector was established.

The candidate `ORDERED` policy preserves the cause at both controlled gates but serializes user throwables on the event path; this is disclosed as unresolved, and `java/propagate.patch` and `java/ordered.patch` are explicitly not recommended for upstream use as-is. The properties were not weakened to make a policy pass.

## Review status

Prior adversarial review is in `REVIEW.md` and `TEST-REVIEW.md`; all four findings marked superseded were verified against the current spec and logs. A fresh-context adversarial review was commissioned during finalization. It independently verified all 55 runs against the raw logs (no count mismatches, no `generated < distinct`, all verdict labels agree), confirmed the decisive traces reach their target states, and confirmed the stall is a genuine stutter rather than a fairness artifact. **No High-severity finding disproves the central claim.**

Its six Medium/Low findings were fixed in the model, harness and manifests rather than only documented. No property was weakened to make a check pass.

| Finding | Severity / confidence | Fix and evidence |
|---|---|---|
| Unbounded stutter between the FAILED CAS and cause publication over-approximates Java's window | Medium / High | Added `Publishes`; it verifies for all five policies, proving phase 1 cannot stutter forever under `WF(Publish)`. The finite gap models `findThrowable` + log, widened only by the replay's synthetic latch. |
| `Recover` is a flag flip with no successor-owned event slots and resets no events | Medium / High | Events carry an `owner` attempt; `FenceOld` moves pending attempt-1 events to a terminal state before recovery and resets the timer. `OldEventFenced` and `NoLate` verify normally and fail under `stale`. |
| `Recognition` accepts any `~Live`, so independent detection satisfies it | Medium / High | Added `recognizedBy` and `RecognitionByEvent`; it is an expected counterexample whose trace shows post-removal detection winning. Attribution is now measured, not assumed. |
| `PublishedCause` covers `known → required` but not bare-rejection masking | Low / High | Added `PublishedCauseBare`: `ORDERED` verifies, `PROPAGATE_CAUSE` produces a counterexample. |
| Stock manifest left one `Progress` row inconclusive; retry only in the journal | Low / High | Added `make stock` / `stock/run.py`; the regenerated stock matrix has no inconclusive rows. The old retry log is retained from the prior revision. |
| Headline numbers came from a locally modified TLC class | Low / High | Both manifests now record `runtime`; the stock matrix uses the unmodified JAR. |

Acceptance criteria still only partially met within the stated scope, disclosed in README: Linux/CI execution not yet recorded (workflow present, unrun); source traceability is mechanical digest+anchor checking, not semantic equivalence; fairness choices are asserted and probed by controls, not derived from Java.

## Verification limitations

- The model is a bounded abstraction of one TM, one JM, one attempt and one event set. It does not verify Flink as a whole.
- The phase-1 gap is finite (`Publishes` verifies) and models the Java `findThrowable` + log window; the replay widens it with a synthetic latch to expose the race. No wall-clock bound is claimed.
- Restart is one replacement attempt with old events fenced before it; the successor has no event submissions of its own and full-job recovery across restart is not proven.
- `Recognition` is checked with faults disabled and does not attribute recognition; `RecognitionByEvent` is an expected counterexample witnessing post-removal detection. `PublishedCauseBare` shows `PROPAGATE_CAUSE` still loses the bare-rejection cause.
- Withholding cleanup does not withhold heartbeats. No unconditional independent detector is established; an indefinite stall depends on continued heartbeats and no other detection route.
- `ORDERED` serializes user throwables on the event path; serialization may run user code, block or exceed RPC limits. The candidate patches are not recommended for upstream use as-is.
- Focused Flink runtime tests ran under JDK 17 and JDK 21. The expanded Java 21 run includes real JobMaster deployment reconciliation tests (149 tests, 0 failures/errors, 2 skipped; `reports/implementation/expanded-suite-jdk21.log`). The held-cleanup TaskExecutor and real JobMaster checks are separate fixtures. Linux and CI execution are not yet recorded. The local matrix uses a modified FPSet class; the stock matrix uses the unmodified JAR and both manifests record their runtime.
- `sources.py` verifies pinned digests and line anchors, not Java↔TLA+ semantic equivalence.

## Extension: FLINK-39414 partition retention

The second executable case is a small, bounded check of the TaskExecutor cleanup decision. The Jira describes slow lifecycle tests, and PR [#30388](https://github.com/apache/flink/pull/30388) makes the cleanup timer manually triggerable; neither source claims a new production defect. The model maps `disconnectJobManagerConnection`, its timer callback, `getAndRetainPartitionWithMetrics`, `scheduleResultPartitionCleanup`, and `TaskExecutorPartitionTrackerImpl.stopTrackingAndReleaseJobPartitionsFor` at Flink revision `ca17e52868e2da8995c9d7a2dcb942c083a28bc1`. Method correspondence and assumptions are in `specs/partition-lifecycle/README.md`.

`make check CASE=FLINK-39414` parses and checks retain, no-retain, and no-recovery configurations, an early-release negative control, and a two-epoch timer comparison. The one-episode runs completed at 14/10, 19/12, 11/8 and 15/11 generated/distinct states, respectively; the multi-epoch current-policy counterexample and fenced comparison explored 11/9 and 44/26. Maximum depth was 9. Raw TLC logs and JSON manifests are in `reports/FLINK-39414/`. The retained configuration includes an `EventuallyRetained` witness; no-retain checks `CleanupRequestReached`; the mutant violates `RetainedPartitionsRemainAvailable`.

The one-episode model is a method-level abstraction of one job recovery episode, two partitions and one timer; it forces retention before the timer in its retained scenario. The multi-epoch extension then models two loss/reconnect episodes and one timer per epoch. Its counterexample shows timer 1 deciding cleanup after loss 2 but before timer 2. A deterministic test based on PR #30388 reproduces the same Java ordering: the isolated test passes 1/1, and the full `TaskExecutorPartitionLifecycleTest` class passes 11/11 on Java 21 (`reports/implementation/partition-epoch-test.log`, `partition-lifecycle-suite-jdk21.log`). This confirms the ordering is feasible, but not that timer reset is a Flink contract. Whether early cleanup is a defect remains unconfirmed pending that contract decision. The fenced comparison is an abstract candidate, not an implementation patch.

An adversarial model review is recorded in `specs/partition-lifecycle/REVIEW.md`. It caught and fixed an initial over-broad retained-partition invariant, and it records the unresolved timer cutoff and multi-epoch questions. This is author review, not an independent review.

## Additional protocol probes

The requested five candidate protocols are now executable under `make check CASE=PROTOCOLS`, with the existing partition-timer model serving as the third candidate. The same 16 configurations were rerun with the unmodified TLC JAR using `make protocol-stock-check`; local and stock outcomes and state counts match. Eight runs verified their configured bounded properties or fence-only comparisons, while eight produced explicitly expected negative-control, reachability, or current-policy counterexamples. Per-run spec/config SHA-256, runtime, commands, generated/distinct states, depth, time, exit code and raw output are in `reports/protocol-expansion/results.json` and `reports/protocol-expansion/stock/results.json`.

- **Checkpoint abort / late acknowledgment:** two tasks, one checkpoint, one in-flight acknowledgment. TLC checks that abort remains terminal for checkpoint completion and that a fair timeout settles pending checkpoints. It separately models the implementation detail that late task state may still register shared state after the pending checkpoint was removed. The late-ack witness and an accept-late-ack mutation are both detected.
- **Attempt fencing:** two attempt IDs. Restart is enabled by an explicit independent scheduler-recognition event; after replacement installation, a delayed failure response from the removed attempt must not fail the successor. The old-response trace and ignore-attempt-ID mutation are both detected.
- **Partition cleanup timer:** the two-epoch current-policy trace remains a counterexample to `CleanupTriggeredByLatestLoss`; the abstract fenced comparison verifies. The registration-window contract remains unresolved, so no production defect is claimed.
- **Regional failover:** three regions in a chain. A missing input pulls its producer into the restart closure, consumers are included, and restarted consumers require available inputs. The full closure and progress checks pass under fair closure traversal, resource availability and restart scheduling; the missing-input mutant is detected.
- **AdaptiveScheduler and leadership handoff:** one callback, one rescale transition, two leader terms. Fence-only configs show each guard suffices for the targeted handoff; the same-leader rescale-only config tests state identity independently, and its no-state-fence mutant is detected. Removing both callback fences across handoff also produces a counterexample. This is an abstract composition of `AdaptiveScheduler.runIfState` and JobMaster lifecycle shutdown, not a proof of leader-election/RPC fencing.

All four newly added probes are bounded abstractions, not Java proofs. No implementation regression tests or production patch were added for them in this increment. Their source anchors and omissions are listed in `specs/protocol-expansion/README.md`; `sources.py` now checks 37 pinned source snapshots. Linux/CI execution and expansion to multiple simultaneous checkpoints, multiple failover failures, resource starvation, or concurrent rescale callbacks remain open.

A fresh-context reviewer rechecked the three previously identified model gaps after remediation; see `specs/protocol-expansion/REVIEW.md`. The reviewer confirmed the cited gaps were addressed but did not rerun TLC or audit every trace/source mapping. Local and stock runs were rerun by the author and matched for all 16 configurations.

## Deliverables

Local repository, pinned toolchain, executable FLINK-40078 and FLINK-39414 models, policy configurations, executed TLC results and traces, assumptions/properties, source mapping, mutation results, deterministic Java regression patches (`java/cleanup-delay.patch`, `java/heartbeat-liveness.patch`, `java/partition-timer-epoch.patch`), experimental candidate patches, independent review for FLINK-40078, author review for the new partition model, CI workflow, extension roadmap (`JOURNAL.md`), and assignee collaboration note (`COLLABORATION.md`) are all present. The CI workflow is local-only; its schedule remains commented out pending approval.
