# Fork CI evidence · 16 December 2026

[Push CI](https://github.com/slachiewicz/flink/actions/runs/49609266854) succeeded on b0295f4b, including default Java 17 tests. Its tree matches ff24968a (a7b74272e656ccfb23a5fe7fecf724619995b870). The [manual nightly](https://github.com/slachiewicz/flink/actions/runs/49640663081) ran a different matrix on ff24968a. Java 21 and AdaptiveScheduler tests jobs passed.

* [Java 11](https://github.com/slachiewicz/flink/actions/runs/49640663081/job/152890720614) exited 1. One failure among 1,116 tests. SinkV2ITCase.writerAndCommitterRecoveryPreservesExactlyOnceAcrossRestore failed the global committer assertion at lines 277 and 324.
* [Java 25](https://github.com/slachiewicz/flink/actions/runs/49640663081/job/152891125362) exited 143. Dumps at 00:38 and 00:48 UTC show StateCheckpointedITCase.StringGeneratingSourceFunction.run at line 178. Cancellation watchdog thread names include attempt 109498. This suggests repeated recovery. A terminal-state stall has not been demonstrated.

Run each class separately on base and head under matching JDK and nightly profiles with a bounded timeout. Capture first failure and restart counts for Java 25, missing or duplicate commit IDs for Java 11. Compare event rejection and final notification ordering before assigning causality. Neither failure is established as related or unrelated to FLINK-40078. No reruns were triggered.
