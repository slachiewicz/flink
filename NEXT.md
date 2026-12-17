# FLINK-40078 contribution plan

**Decision to make.** Can the existing FAILED guard preserve the original error without making scheduler detection depend indefinitely on cleanup? Keep the scope on required events for the current failed attempt. Treat other coordination improvements as separate changes.

## 1. Establish the contribution boundary now

- [JIRA](https://issues.apache.org/jira/browse/FLINK-40078) was open and assigned to imannova on 16 December 2026. The latest of eight comments offers handover and asks a maintainer to reassign it. Nine history entries were retrieved. Check current assignment and [PR #30384](https://github.com/apache/flink/pull/30384) reviews immediately before collaboration. The handover request is not a recorded reassignment.
- Keep a single discussion on the open PR if the user later approves external communication. Do not open a competing PR, update the branch, change JIRA, or publish this lab. Send the smallest new evidence to the assignee and maintainers for review. Avoid implying that a model determines ownership.
- Confirm the tested head is still ff24968ae2ea141ee7bf950e5c31911a81207141 and base is 60d21c286de62ac4e5d3ed05dcdc323982dcfe8e. Compare changed files and revalidate source mappings on drift. Preserve the independent local commit 2a4f78e9b49 separately.

**Exit** — current review state, contribution owner and exact revision documented. Read-only research can continue while reassignment is pending.

## 2. Establish build capacity and reproduce in Flink

Available disk briefly dropped to roughly 250 MiB and recovered to 8.7 GiB. Recheck before building. No user files were deleted. Use an existing larger build volume or reclaim space with the owner's approval before a reactor build. Estimate the needed space from a comparable build including Maven cache, target directories and temporary tests. Use a separate clone with detached worktrees for base and head. Never apply experiments to the existing checkouts.

1. Run the existing scheduler test on each untouched revision under the project's supported JDK 17. Save exact Maven, Java, Git versions, test counts and Surefire XML.
2. Run git apply --check on java/assignee-test.patch and apply only in the isolated worktrees. It has no TLC dependency. Inspect whether a fork test already proves the same outcome. Prefer extending an existing test if so.
3. Start with the focused command below, then remove the method filter to exercise the class. Use the actual project wrapper and module settings where required.

```sh
mvn -pl flink-runtime -am -Dtest=OperatorCoordinatorSchedulerTest#failedTaskEventRejectionDoesNotMaskDelayedFailureReport -Dsurefire.failIfNoSpecifiedTests=false test
```

4. Verify the selected test actually ran. A skipped module, compilation error or infrastructure failure is inconclusive. Require base failure on premature FAILED and fork success with the application cause after the delayed report. Repeat with SubtaskGatewayImplTest, OperatorCoordinatorHolderTest, TaskTest and relevant TaskExecutor tests. Run formatting and checkstyle on the final minimal diff.
5. Check both the successful [fork run](https://github.com/slachiewicz/flink/actions/runs/49609266854) and [nightly failures](https://github.com/slachiewicz/flink/actions/runs/49640663081). The successful run used b0295f4b268e1f739941fc107fd94b6cc838a5dd, with the same Git tree a7b74272e656ccfb23a5fe7fecf724619995b870 as the squashed head. Neither run tested this new patch. See [CI triage](CI-NOTES.md). Isolate the Java 11 sink assertion and Java 25 repeated recovery before attributing either to the guard.

**Exit** — independently reproducible red/green Surefire evidence and a minimal test diff. Local fallback today is bash java/standalone.sh under JDK 17. It uses pinned source overlays and older test binaries.

## 3. Decide the liveness question before changing production code

Build a deterministic TaskExecutor integration fixture for the blocked-cleanup case. Use the scheduling technique from [#30388](https://github.com/apache/flink/pull/30388), explicit latches, manually triggered main-thread actions and real attempt IDs.

1. Start a task and await RUNNING. Throw a unique application exception. Hold cleanUp. Assert FAILED, incomplete termination, registration in the slot table and no terminal update. Always release the gate in finally.
2. Send a required event through the real TaskExecutor gateway. Drain the JM callback queue. Assert exceptional caller completion and an exceptional checkpoint wait captured before delivery. Take a second snapshot after completion to test the tracker boundary.
3. Trigger repeated heartbeats and reconciliation with cleanup held. Inspect the reported attempt ID, scheduler state and any scheduled recovery mechanism. Enumerate independent cancellation, checkpoint timeout, coordinator error and task watchdog routes. A finite wait is evidence of delayed recognition only. A guaranteed fallback must be backed by an enabled mechanism and its service assumptions.
4. Branch deterministically. Release cleanup and deliver the report. Separately drop that report after removal and trigger reconciliation. Separately disconnect before removal. Capture which cause wins and whether recovery occurs. Distinguish slot reclamation from JM recognition.
5. Repeat with restart disabled and enabled, then AdaptiveScheduler. Use a real remote RPC channel for a serializable application failure, a classloader-only exception, oversized payload, message-only legacy rejection and timeout. Verify transport shape and caller failure.

**Exit** — a table per scheduler and fault with registered ID, callback outcome, first recognized cause, restart eligibility, replacement ID and resource release. If an independent bound exists, encode its actual trigger. Otherwise report the precise missing guarantee to reviewers as a conditional concern.

## 4. Choose the narrowest defensible correction

| Evidence | Decision | Required countercheck |
|---|---|---|
| A guaranteed independent detector exists under held cleanup | Keep the fork guard if maintainers agree | Prove its enabling conditions and duration across both schedulers |
| No detector, but cause is safely available | Compare prepublication and lock-based handoff in isolation | Two distinct concurrent writers, cancellation, visibility, stale attempt, serialization stalls |
| No detector and cause unavailable | Evaluate an attempt-scoped timer or earlier notification | Normal report cancels timer, late timer cannot hit successor, expiry may lose diagnostics |
| Serialization blocks or executes user code on the RPC thread | Reject current propagation patches for production | Design off-thread bounded diagnostics and retain independent recovery |

Use a barrier before competing transitions and record which compare-and-set wins. Assert the event carries that writer's cause only. Check null and nested cancellation explicitly. Do not hold a lock while traversing or serializing user exceptions. Compare the other local lock-based change on its own base. Do not merge unrelated changes. If no design preserves both properties, present the conflict for maintainer decision.

## 5. Refine the verification evidence

- Split terminal completion of the tracked transport future from execution of its queued callback. Old uncompleted RPCs fail at attempt termination. A captured callback can still be queued. Model these separately and require witnesses for each. Replace impossible stale-response mutants with a delayed callback targeted to a live successor.
- Separate rejection from missing registration and RPC timeout, then add non-pending deployment status, heartbeat sampling and processing order. Derive loss of connectivity independently of task failure. Keep the current finite matrix as a comparison baseline.
- Include two simultaneous FAILED writers and cancellation in a small publication-only model. Avoid multiplying unrelated checkpoint states into it. Add checkpoint snapshot subsets and timer cancellation only after the integration fixture establishes an ordering.
- Run stock TLC with fixed fingerprints and a second fingerprint for decisive traces. Require exact property, expected transition and final state, parser and timeout negative tests, machine-readable witnesses where supported and CI drift checks for the current fork head. Keep schedules off.

**Exit** — each new trace is classified against a deterministic replay or documented assumption. A model pass applies only to its stated bounds.

## 6. Review and handoff

Prepare a private packet with one test patch, exact SHAs, focused commands, base and fork logs, the minimal trace and the unresolved decision. Include the implementation patch only after the concurrency and transport checks pass. Ask for explicit approval before sharing. After this case stabilizes, start the two-partition ownership investigation in JOURNAL.md.

## 7. Finish checklist

1. Run `python3 audit_report.py` and `git diff --check`. Confirm `review-fixes` tracks `origin/review-fixes` and contains the audit/report commits. The branch is a formal-verification repository hosted at the personal `slachiewicz/flink` remote. Keep that distinction clear in any PR or collaborator note.
2. Re-run the focused Maven test in a clean isolated base worktree after resolving the Maven cache lock. Run the same focused test on the fork head. Save Surefire XML and full logs. The standalone harness is supporting evidence, not a substitute.
3. Run surrounding Task, SubtaskGatewayImpl, OperatorCoordinatorHolder and TaskExecutor tests. Then run the focused module test suite on JDK 17. Record any Java 11/25 matrix failures independently of this race.
4. Exercise held cleanup through TaskExecutor and JobMaster. Establish whether heartbeats, reconciliation, timeouts, or disconnect detect the failed attempt. Repeat on DefaultScheduler and AdaptiveScheduler, with restart enabled and disabled.
5. Resolve with maintainers whether the current suppression has an acceptable recovery bound. Do not recommend cause forwarding on the event RPC thread until serialization, cancellation and competing-writer behavior are tested.
6. If the single scheduler test remains useful, prepare a minimal patch against the current PR head. Confirm issue ownership and review status at that time. Share it only after explicit approval. Do not open a parallel PR.
7. Refresh the model from any implementation changes, run the stock TLC matrix, audit raw traces and manifests, and update the report. CI/Linux remains outstanding until executed.

**Completion criteria** — focused base/fork Maven test is reproducible; liveness behavior is demonstrated under held cleanup or explicitly left conditional; remaining limitations are accurately reported; repository and report status agree.
