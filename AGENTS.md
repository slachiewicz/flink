# Contributor workflow and guardrails

This repository contains independent research models and test patches. It is not the Apache Flink production repository. Do not edit Flink source in the main checkout. Put implementation experiments in a detached, isolated worktree, record its base revision, and restore temporary build-file workarounds byte-for-byte.

## Before changing a case

1. Read the case README, assumptions, source mapping, latest report, and relevant raw TLC traces.
2. Record current Git status, branch, revision, worktrees, disk space, tool versions, and model hashes. Never overwrite unknown or existing work.
3. Identify the exact Flink revision and call paths. Distinguish source facts, model assumptions, environmental assumptions, correctness properties, and hypotheses.
4. Make the smallest model that preserves observable interleavings. Bound actors and messages explicitly. Split Java operations whenever another thread or callback can observe an intermediate state.

## Modeling and checking

- State protocol scope, participants, variables, atomic actions, channels, ordering, failures, fairness, properties, abstraction limits, and source correspondence in the case README.
- Keep safety separate from liveness. Justify each fairness assumption. Never assume cleanup, connectivity, message delivery, or restart success in the scenario meant to challenge it.
- Include type checks, reachability witnesses for important antecedents, terminal semantics, bounded constants, and a reason for deadlock-check settings.
- A passing TLC run is evidence only for the checked finite model. A counterexample is a candidate ordering, not automatically a Flink defect.
- Record the specification/configuration digests, exact command, tool and runtime, constants, workers, generated/distinct states, depth, time, exit code, raw output, and whether exploration completed.
- Keep expected negative controls explicit. A mutation is detected only when the intended property fails with a relevant trace; parser errors and timeouts are not mutation kills.
- Do not weaken desired properties to make a policy pass. Classify each trace against Java feasibility and source evidence.

## Java implementation evidence

- Translate only a validated, implementation-feasible ordering into a deterministic Java test.
- Prefer Flink's existing latches, manually triggered executors, termination futures, and RPC test utilities. Do not manufacture races with sleeps.
- Run against an isolated base and candidate where practical. Include setup failures and skipped tests in reports; they are not passing evidence.
- Restore temporary Java mutations. Do not include production fixes unless they are justified by source inspection and implementation-level evidence.
- Keep test patches separate from production patches. State which fixture components are real and which are fakes.

## Traceability and reports

- Pin source revisions and method anchors in `source-mapping.json` or a case mapping. `sources.py` checks file digests and method anchors; it does not prove semantic equivalence.
- Store raw output and machine-readable plus human-readable summaries together. Do not manually duplicate generated counts.
- Keep a chronological execution journal. Update limitations when new evidence arrives; do not silently replace old failed or inconclusive runs.
- Run `make validate`, the relevant `make check CASE=...`, report audit, source mapping validation, workflow lint, and `git diff --check` before committing.

## Community and publication restrictions

- Do not contact assignees or maintainers, comment on Jira/GitHub, change assignments, open upstream PRs, push Flink production branches, or enable scheduled workflows without explicit user authorization.
- External publication of this research requires explicit user approval. An earlier approval applies only to the named repository/branch and action; do not infer broader permission.
- Respect existing issue ownership. Collaboration notes must be factual, concise, and avoid implying that a model establishes ownership or superiority over a contributor.
- Never claim that Flink is formally verified. Describe the exact bounded model and implementation evidence instead.
