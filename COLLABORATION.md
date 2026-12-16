# Private note for the FLINK-40078 assignee

I reproduced the event-loss race in an isolated Task and DefaultScheduler replay. When the rejection wins, the original scheduler failure chain still contains event loss after a delayed application update. The FAILED guard preserves the application error once the update arrives.

One edge case may be worth testing together. With cleanup held, the task remains registered and the gateway no longer requests failover. I observed RUNNING before the report. An indefinite stall depends on continued heartbeats and no other detection. I have not established that outcome in a cluster.

There is also a window after the FAILED CAS before failureCause is assigned. A controlled Throwable.getCause pause exposes it. An experimental ordered write preserved the cause at both gates, but moving exception serialization onto the event path needs scrutiny. I can share the reproducers for review if useful.
