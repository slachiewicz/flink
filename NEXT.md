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
2. **Done, JDK 17:** the focused scheduler test has Maven red/green evidence on the base and fork behavior in an isolated worktree. Initial Maven attempts failed before test execution; the later run used a temporary POM workaround, restored byte-for-byte.
3. **Done for the focused runtime set:** under JDK 17, Task, SubtaskGatewayImpl, OperatorCoordinatorHolder, OperatorCoordinatorScheduler and TaskExecutor tests passed (142 tests, zero failures/errors, two skipped). After formatting, the expanded suite under JDK 21 also passed (149 tests, zero failures/errors, two skipped), including both JobMaster deployment reconciliation classes. Full runtime suite, Linux, and broader supported-JDK matrix remain outstanding.
4. **Partially done:** Task and TaskExecutor tests now hold cleanup deterministically. The TaskExecutor test observes a locally FAILED attempt still registered and included in a heartbeat deployment report; it also observes no terminal report until cleanup is released. Its JobMaster gateway is fake. The existing real-JobMaster reconciliation tests pass separately, including matching deployment reports, but no single fixture yet feeds the held-cleanup TaskExecutor payload through JobMaster into the scheduler. Repeat this combined flow on DefaultScheduler and AdaptiveScheduler, with restart enabled and disabled.
5. Resolve with maintainers whether the current suppression has an acceptable recovery bound. Do not recommend cause forwarding on the event RPC thread until serialization, cancellation and competing-writer behavior are tested.
6. If the single scheduler test remains useful, prepare a minimal patch against the current PR head. Confirm issue ownership and review status at that time. Share it only after explicit approval. Do not open a parallel PR.
7. Refresh the model from any implementation changes, run the stock TLC matrix, audit raw traces and manifests, and update the report. CI/Linux remains outstanding until executed.
8. **FLINK-39414 hypothesis, Java-feasible but contract unresolved:** `java/partition-timer-epoch.patch` shows a timer from a first loss can trigger cleanup during a later recovery while the later timer is still pending. Confirm whether `taskmanager.registration.timeout` restarts for each JobManager loss before proposing a production change. The patch is based on PR #30388's test commit and is local research only.

**Completion criteria** — focused base/fork Maven test is reproducible; liveness behavior is demonstrated under held cleanup or explicitly left conditional; remaining limitations are accurately reported; repository and report status agree.

## Focused Maven phase attempt (2026-12-17)

The exact-base test patch applies cleanly in `/private/tmp/flink-formal-base` at `60d21c286de62ac4e5d3ed05dcdc323982dcfe8e`. Three focused Maven invocations were attempted under Corretto 17:

- `mvn -o -pl flink-runtime -am ... test` first stopped on a Maven cache lock.
- Retrying online reached reactor model validation, then failed before tests because `flink-python/pom.xml` declares `maven-dependency-plugin` twice.
- `mvn -f flink-runtime/pom.xml ... test` passed module model parsing but could not resolve this source revision's `2.5-SNAPSHOT` sibling test artifacts from the configured Red Hat repository.
- `mvn -pl flink-runtime ... test` again hit the root `flink-python` duplicate-plugin model error.

Those initial attempts did not execute the focused test. This was later resolved using a temporary, restored POM workaround in the detached worktree; see the subsequent red/green result. The separate TaskExecutor RPC setup issue was subsequently resolved by packaging the missing test RPC modules, as recorded below.

## Focused Maven base/fork result (2026-12-17)

The focused scheduler test now has a Maven red/green result in one detached worktree. Base `60d21c286de62ac4e5d3ed05dcdc323982dcfe8e` failed the intended intermediate assertion, `expected RUNNING but was FAILED`. Applying the three production-file changes from fork head `ff24968ae2ea141ee7bf950e5c31911a81207141` made that same test pass: Surefire reports `Tests run: 1, Failures: 0, Errors: 0, Skipped: 0`.

The command used JDK 17, `-pl flink-runtime -am`, the focused test selector, `-Denforcer.skip=true`, `-Dspotless.skip`, `-Dcheckstyle.skip`, and `-Drat.skip`. To get past a pre-existing duplicate `maven-dependency-plugin` declaration in `flink-python/pom.xml`, that declaration was removed only for the local Maven invocation and restored byte-for-byte afterward. This is a focused test result, not a clean full-project build or full surrounding-suite result. The detached worktree retains the test and fork production patch for inspection at `/private/tmp/flink-formal-base`.

The first surrounding-suite attempt passed four test classes but all 37 `TaskExecutorTest` cases errored during `TestingRpcService` initialization because the runtime Pekko dependency directory had not been created. This was setup failure, not a test assertion failure. Packaging `flink-rpc-akka` and `flink-rpc-akka-loader` created the test RPC artifact; the initial package attempt hit an Aether local-repository lock, and the retry with local repository access succeeded.

## Held-cleanup liveness source review (2026-12-17)

Source inspection confirms an important conditional liveness risk, but it is not yet a deterministic TaskExecutor/JobMaster reproduction. In `Task.doRun`, `transitionStateOnFailure` runs before resource cleanup, but `notifyFinalState()` is called only after cleanup in the `finally` block. `TaskManagerActionsImpl.updateTaskExecutionState` handles terminal notifications asynchronously via `unregisterTaskAndNotifyFinalState`, which removes the task from the slot table and sends its final state to JobMaster. Until that callback, TaskExecutor's heartbeat payload iterates `taskSlotTable.getTasks(jobId)` and includes the attempt ID even when its local state has become `FAILED`. `JobMaster.TaskManagerHeartbeatListener.reportPayload` calls `DefaultExecutionDeploymentReconciler`, which fails only expected attempts absent from the reported deployment set. Thus a task stuck in cleanup remains reported as deployed and this reconciliation route does not independently recognize its failure. The `SUPPRESS_FAILED` gateway path suppresses event-loss failover in that state, so scheduler recognition depends on eventual final-state notification or another detector (for example TaskManager disconnect); no bounded fallback has been established.

This evidence does not establish that all runtime configurations stall: disconnects, other failure routes, and external cleanup completion remain possible. `java/cleanup-delay.patch` covers the Task-side delay; `java/heartbeat-liveness.patch` covers TaskExecutor registration and heartbeat reporting while cleanup is held. Separate real JobMaster reconciliation tests passed, but they do not consume this test's payload or drive the same scheduler fixture. The full JobMaster/scheduler stall remains a conditional hypothesis, not a reproduced end-to-end failure. TaskManager loss cases remain open. No Flink source changes were made in the main checkout; the detached validation worktree contains test patches plus the fork production changes and scheduler test.

The package command `mvn -pl flink-rpc/flink-rpc-akka,flink-rpc/flink-rpc-akka-loader -am -DskipTests -Denforcer.skip=true -Dspotless.skip -Dcheckstyle.skip -Drat.skip package` eventually succeeded after an isolated retry with access to Maven's local repository. The test reactor command then passed: `mvn -pl flink-runtime -am -Dtest=SubtaskGatewayImplTest,OperatorCoordinatorHolderTest,OperatorCoordinatorSchedulerTest,TaskTest,TaskExecutorTest -Dsurefire.failIfNoSpecifiedTests=false -Denforcer.skip=true -Dspotless.skip -Dcheckstyle.skip -Drat.skip test`. Its complete output is retained at `reports/implementation/taskexecutor-suite-jdk17.log`; final counts: 142 tests, zero failures/errors, two skipped. The temporary duplicate-plugin workaround to `flink-python/pom.xml` was restored and verified byte-for-byte. The new TaskExecutor held-cleanup heartbeat test passed in the final suite.

## Post-format validation (2026-12-17)

Flink Spotless initially failed under the host's default Java 27 because the pinned google-java-format raised a javac `NoSuchFieldError`. Running Spotless with installed Java 11 and the temporary, restored duplicate-plugin workaround formatted only `OperatorCoordinatorSchedulerTest.java` and `TaskExecutorTest.java`; a subsequent Spotless check passed. A JDK 11 test attempt stopped in `testCompile` with `invalid target release: 17`; no tests ran in that attempt. The formatted sources then passed the expanded focused test run under installed Java 21: `mvn -pl flink-runtime -am -Dtest=SubtaskGatewayImplTest,OperatorCoordinatorHolderTest,OperatorCoordinatorSchedulerTest,TaskTest,TaskExecutorTest,JobMasterExecutionDeploymentReconciliationTest,DefaultExecutionDeploymentReconcilerTest -Dsurefire.failIfNoSpecifiedTests=false -Denforcer.skip=true -Dspotless.skip -Dcheckstyle.skip -Drat.skip test`. Surefire reports 149 tests, 0 failures/errors, 2 skipped. The real JobMaster tests and TaskExecutor held-cleanup test use separate fixtures; this is not an end-to-end scheduler reproduction. Full output: `reports/implementation/expanded-suite-jdk21.log. The POM SHA-256 after restoration remains `f65a3108fdb266354d53eb141fda7ae25808b7205665966b9c8a41f8ca31d6e5`. Formatting changes are whitespace/line wrapping only; the updated test patch is `java/heartbeat-liveness.patch`.
