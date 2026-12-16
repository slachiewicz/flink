# FLINK-40078 formal-verification proof of concept — final report

Status: **proof of concept complete and reproduced locally**. This is local research on an issue assigned to another contributor. Nothing was pushed, published, scheduled, or posted, and no Apache Flink working tree was modified. Formal-model results apply only to the stated finite bounds; they do not verify Flink.

## Evidence separation

| Layer | Artifact | What it establishes | What it does not establish |
|---|---|---|---|
| Abstract model | `OperatorEventFailure.tla`, `reports/all.json`, `reports/all.md`, `stock/reports/all.json` | Bounded safety/liveness outcomes for five policies and their negative controls | Java equivalence, real timing, cluster-level recovery |
| Source traceability | `source-mapping.json`, `sources.py` | Pinned-revision file/method anchors and SHA-256 identity | Semantic equivalence between Java and TLA+ |
| Implementation replay | `java/assignee-test.patch`, `java/standalone.sh`, `reports/java.log`, `reports/restart.log`, `reports/java-mutation.log` | Deterministic ordering of real `Task`/gateway code with manually advanced callbacks | Full reactor build, real RPC transport, AdaptiveScheduler, slot reclamation |
| Independent review | `REVIEW.md`, `TEST-REVIEW.md` | Adversarial findings and their resolution/supersession | A claim that all unresolved concerns are fixed |

Pinned revisions: base `60d21c286de62ac4e5d3ed05dcdc323982dcfe8e`, branch head `ff24968ae2ea141ee7bf950e5c31911a81207141`. Pinned tool: `tla2tools.jar` SHA-256 `936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88` (TLC 2.19). Full environment, per-run hashes, commands, counts and output references are in `reports/all.json` and `stock/reports/all.json`; these are the reproducibility manifests.

## Reproduction run in this session

Commands were run from the repository root. Observed outcomes:

- `make validate` → SANY parsed `OperatorEventFailure.tla`; 29 pinned source snapshots checked.
- `make check-all` → exit 0; every run's `actual == expected`.
- `make mutations` → exit 0; every run's `actual == expected`.
- `make java` (JDK `17.0.20-amzn`) → exit 0; 9 + 1 tests successful, 0 failed.
- `RESTART=true make java` → exit 0; 9 + 1 tests successful, 0 failed.
- `bash java/mutation.sh` → exit 0; "Both the gateway and scheduler detected missing early publication".
- `actionlint .github/workflows/model-check.yml` → exit 0; `zizmor` → no findings.

Regenerating the reports changed only timestamp-bearing metadata in logs; all verdicts matched the committed evidence, so the committed reports were restored unchanged.

Verified: `make check-all && make mutations` → all expected outcomes matched.
Verified: `make java` and `RESTART=true make java` under JDK 17 → 9+1 tests pass per variant.

## Acceptance criteria

Each criterion is mapped to the artifact that carries the evidence, not restated as a duplicated summary.

1. **Spec parses and executes** — `make validate` (SANY), `reports/all.json` (55 executed runs). Stock-TLC runs in `stock/reports/all.json`.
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
12. **No unauthorized external writes** — `git log`, clean working tree, no remotes configured in this repository.

## Confirmed finding and unresolved conflict

The reproduced defect is a cause-masking race: when a required operator event is rejected after the task's `FAILED` CAS but before the application cause is published, the event-loss failover can become the recorded job failure, and a delayed final-state report does not overwrite it. The fork's `FAILED` guard preserves the application cause once the update arrives (`reports/standalone-f.log`), but with cleanup held the scheduler can stay RUNNING indefinitely if no independent detector fires (`reports/SUPPRESS_FAILED-Recognition---1-000.log`). No unconditional detector was established in the model or the Java fixture.

The candidate `ORDERED` policy preserves the cause at both controlled gates but serializes user throwables on the event path; this is disclosed as unresolved, and `java/propagate.patch` and `java/ordered.patch` are explicitly not recommended for upstream use as-is. The properties were not weakened to make a policy pass.

## Review status

Prior adversarial review is in `REVIEW.md` and `TEST-REVIEW.md`; all four findings marked superseded were verified against the current spec and logs. A fresh-context adversarial review was commissioned during finalization. It independently verified all 55 runs against the raw logs (no count mismatches, no `generated < distinct`, all verdict labels agree), confirmed the decisive traces reach their target states, and confirmed the stall is a genuine stutter rather than a fairness artifact. **No High-severity finding disproves the central claim.**

Its Medium/Low findings are precision issues about how results are worded, not model defects; the model and properties were deliberately left unchanged rather than weakened to improve a verdict.

| Finding | Severity / confidence | Disposition |
|---|---|---|
| Unbounded stutter between the FAILED CAS and cause publication over-approximates Java's `findThrowable`+log window, widened by a synthetic latch in the replay | Medium / High | Recorded as a limitation below; arbitrary phase-1 delay is an over-approximation used to expose the window, not a measured Java timing claim. |
| `Recover` is a flag flip with no successor-owned event slots; `Recover` resets no events/timer/checkpoint | Medium / High | Restart claims are narrowed to "distinct attempt ID with fenced callbacks in the replay"; a delayed callback hitting a replacement remains a disclosed conservative model artifact (`Mut=stale`). |
| `Recognition` accepts any `~Live`, so independent detection would satisfy it | Medium / High | Scoped to `Faults = FALSE` configurations in the matrix; the property does not attribute recognition to the required rejection. |
| `PublishedCause` covers `known → required` but not bare-rejection masking | Low / High | Stated as a boundary: it is a targeted control, read together with `Cause`, not a standalone guarantee. |
| Stock manifest leaves one `Progress` row inconclusive; the successful retry is only in the journal | Low / High | Cross-referenced in `REVIEW.md`; the stock retry (`stock/reports/retry.log`, 2687/1066/16) resolves that row. |
| Headline numbers come from a locally modified TLC class; stock was repeated separately | Low / High | Stated explicitly: local runs use `local.py`'s FPSet substitution for RMI-restricted hosts; stock runs were repeated and match on spec hash and counts. |

Acceptance criteria the review found only partially met within the stated scope, all already disclosed in README: Linux/CI execution not yet recorded (workflow present, unrun); source traceability is mechanical digest+anchor checking, not semantic equivalence; fairness choices are asserted and probed by controls, not derived from Java. These are limitations, not silent gaps.

## Verification limitations

- The model is a bounded abstraction of one TM, one JM, one attempt and one event set. It does not verify Flink as a whole.
- Arbitrary phase-1 delay between the `FAILED` CAS and cause publication is an over-approximation; the Java window is `findThrowable` plus logging. The replay widens it with a synthetic latch to expose the race.
- Restart is one replacement attempt with a fenced-callback flag, not successor-owned event state; full-job recovery across restart is not proven.
- `Recognition` is checked with faults disabled and does not attribute recognition to the required event; `PublishedCause` covers only `known → required`.
- Withholding cleanup does not withhold heartbeats. No unconditional independent detector is established; an indefinite stall depends on continued heartbeats and no other detection route.
- `ORDERED` serializes user throwables on the event path; serialization may run user code, block or exceed RPC limits. The candidate patches are not recommended for upstream use as-is.
- Local TLC runs use a locally modified FPSet class; stock TLC was repeated separately with matching spec hash and counts. Linux and CI execution are not yet recorded.
- `sources.py` verifies pinned digests and line anchors, not Java↔TLA+ semantic equivalence.

## Deliverables

Local repository, pinned toolchain, executable spec, five policy configurations, executed TLC results and traces, assumptions/properties, source mapping, mutation results, deterministic Java regression patch, experimental candidate patches, independent review, CI workflow, extension roadmap (`JOURNAL.md`), and assignee collaboration note (`COLLABORATION.md`) are all present. The CI workflow is local-only; its schedule remains commented out pending approval.
