--------------------------- MODULE PartitionTimerEpochs ---------------------------
EXTENDS Naturals, TLC

CONSTANTS Partitions, DelayTimerUntilSecondLoss, FenceStaleTimer

ASSUME Partitions # {} /\ DelayTimerUntilSecondLoss \in BOOLEAN
    /\ FenceStaleTimer \in BOOLEAN

VARIABLES connected, latestEpoch, timersScheduled, timersFired,
          cleanupSet, cleanupRequested, cleanupTriggeredBy,
          tasksTerminated, released

vars == <<connected, latestEpoch, timersScheduled, timersFired, cleanupSet,
          cleanupRequested, cleanupTriggeredBy, tasksTerminated, released>>

Init ==
    /\ connected = TRUE
    /\ latestEpoch = 0
    /\ timersScheduled = {}
    /\ timersFired = {}
    /\ cleanupSet = FALSE
    /\ cleanupRequested = FALSE
    /\ cleanupTriggeredBy = 0
    /\ tasksTerminated = FALSE
    /\ released = {}

Disconnect1 ==
    /\ connected
    /\ latestEpoch = 0
    /\ ~cleanupRequested
    /\ connected' = FALSE
    /\ latestEpoch' = 1
    /\ timersScheduled' = timersScheduled \cup {1}
    /\ cleanupSet' = TRUE
    /\ UNCHANGED <<timersFired, cleanupRequested, cleanupTriggeredBy,
                   tasksTerminated, released>>

Reconnect ==
    /\ ~connected
    /\ latestEpoch > 0
    /\ ~cleanupRequested
    /\ connected' = TRUE
    /\ UNCHANGED <<latestEpoch, timersScheduled, timersFired, cleanupSet,
                   cleanupRequested, cleanupTriggeredBy, tasksTerminated, released>>

Disconnect2 ==
    /\ connected
    /\ latestEpoch = 1
    /\ ~cleanupRequested
    /\ connected' = FALSE
    /\ latestEpoch' = 2
    /\ timersScheduled' = timersScheduled \cup {2}
    /\ cleanupSet' = TRUE
    /\ UNCHANGED <<timersFired, cleanupRequested, cleanupTriggeredBy,
                   tasksTerminated, released>>

FireTimer(epoch) ==
    /\ epoch \in timersScheduled \ timersFired
    /\ (~DelayTimerUntilSecondLoss \/ latestEpoch = 2)
    /\ timersFired' = timersFired \cup {epoch}
    /\ IF (FenceStaleTimer /\ epoch # latestEpoch)
          \/ (connected /\ ~cleanupSet)
       THEN
          /\ cleanupRequested' = cleanupRequested
          /\ cleanupTriggeredBy' = cleanupTriggeredBy
       ELSE
          /\ cleanupRequested' = TRUE
          /\ cleanupTriggeredBy' = epoch
    /\ UNCHANGED <<connected, latestEpoch, timersScheduled, cleanupSet,
                   tasksTerminated, released>>

FireTimer1 == FireTimer(1)
FireTimer2 == FireTimer(2)

CompleteTaskTermination ==
    /\ ~tasksTerminated
    /\ tasksTerminated' = TRUE
    /\ UNCHANGED <<connected, latestEpoch, timersScheduled, timersFired,
                   cleanupSet, cleanupRequested, cleanupTriggeredBy, released>>

ReleasePartitions ==
    /\ cleanupRequested
    /\ tasksTerminated
    /\ released = {}
    /\ released' = Partitions
    /\ UNCHANGED <<connected, latestEpoch, timersScheduled, timersFired,
                   cleanupSet, cleanupRequested, cleanupTriggeredBy, tasksTerminated>>

Next == Disconnect1 \/ Reconnect \/ Disconnect2 \/ FireTimer1 \/ FireTimer2
        \/ CompleteTaskTermination \/ ReleasePartitions

TypeOK ==
    /\ connected \in BOOLEAN
    /\ latestEpoch \in 0..2
    /\ timersScheduled \subseteq {1, 2}
    /\ timersFired \subseteq {1, 2}
    /\ cleanupSet \in BOOLEAN
    /\ cleanupRequested \in BOOLEAN
    /\ cleanupTriggeredBy \in {0, 1, 2}
    /\ tasksTerminated \in BOOLEAN
    /\ released \subseteq Partitions

NoReleaseBeforeTermination ==
    released # {} => cleanupRequested /\ tasksTerminated

CleanupTriggeredByLatestLoss ==
    cleanupRequested => cleanupTriggeredBy = latestEpoch

TimerProgress ==
    \A epoch \in {1, 2} : epoch \in timersScheduled ~> epoch \in timersFired

SecondLossReachable == <> (latestEpoch = 2)

RequestedCleanupProgress == cleanupRequested ~> released = Partitions

SafetySpec == Init /\ [][Next]_vars

ProgressSpec ==
    SafetySpec
    /\ WF_vars(Disconnect1)
    /\ WF_vars(Reconnect)
    /\ WF_vars(Disconnect2)
    /\ WF_vars(FireTimer1)
    /\ WF_vars(FireTimer2)
    /\ WF_vars(CompleteTaskTermination)
    /\ WF_vars(ReleasePartitions)

=============================================================================
