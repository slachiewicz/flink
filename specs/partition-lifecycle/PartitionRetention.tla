--------------------------- MODULE PartitionRetention ---------------------------
EXTENDS Naturals, TLC

CONSTANTS Partitions, RecoveryEnabled, RetentionAllowed, RetentionBeforeTimer,
          TimerChecksRetention

ASSUME Partitions # {} /\ RecoveryEnabled \in BOOLEAN
    /\ RetentionAllowed \in BOOLEAN /\ RetentionBeforeTimer \in BOOLEAN
    /\ TimerChecksRetention \in BOOLEAN

VARIABLES connected, disconnectSeen, cleanupSet, retained, timer, tasksTerminated,
          cleanupRequested, released

vars == <<connected, disconnectSeen, cleanupSet, retained, timer, tasksTerminated,
          cleanupRequested, released>>

Init ==
    /\ connected = TRUE
    /\ disconnectSeen = FALSE
    /\ cleanupSet = FALSE
    /\ retained = FALSE
    /\ timer = "none"
    /\ tasksTerminated = FALSE
    /\ cleanupRequested = FALSE
    /\ released = {}

Disconnect ==
    /\ connected
    /\ ~disconnectSeen
    /\ connected' = FALSE
    /\ disconnectSeen' = TRUE
    /\ cleanupSet' = TRUE
    /\ timer' = IF RecoveryEnabled THEN "armed" ELSE "none"
    /\ cleanupRequested' = IF RecoveryEnabled THEN cleanupRequested ELSE TRUE
    /\ UNCHANGED <<retained, tasksTerminated, released>>

Reconnect ==
    /\ ~connected
    /\ connected' = TRUE
    /\ UNCHANGED <<disconnectSeen, cleanupSet, retained, timer, tasksTerminated,
                   cleanupRequested, released>>

RetainPartitions ==
    /\ RecoveryEnabled
    /\ RetentionAllowed
    /\ RetentionBeforeTimer
    /\ connected
    /\ cleanupSet
    /\ ~cleanupRequested
    /\ timer # "fired"
    /\ retained' = TRUE
    /\ cleanupSet' = FALSE
    /\ UNCHANGED <<connected, disconnectSeen, timer, tasksTerminated,
                   cleanupRequested, released>>

FireCleanupTimer ==
    /\ timer = "armed"
    /\ (~RetentionBeforeTimer \/ retained)
    /\ timer' = "fired"
    /\ cleanupRequested' =
          IF TimerChecksRetention /\ connected /\ ~cleanupSet
          THEN cleanupRequested
          ELSE TRUE
    /\ UNCHANGED <<connected, disconnectSeen, cleanupSet, retained,
                   tasksTerminated, released>>

CompleteTaskTermination ==
    /\ ~tasksTerminated
    /\ tasksTerminated' = TRUE
    /\ UNCHANGED <<connected, disconnectSeen, cleanupSet, retained, timer,
                   cleanupRequested, released>>

ReleasePartitions ==
    /\ cleanupRequested
    /\ tasksTerminated
    /\ released = {}
    /\ released' = Partitions
    /\ UNCHANGED <<connected, disconnectSeen, cleanupSet, retained, timer,
                   tasksTerminated, cleanupRequested>>

Next == Disconnect \/ Reconnect \/ RetainPartitions \/ FireCleanupTimer
        \/ CompleteTaskTermination \/ ReleasePartitions

TypeOK ==
    /\ connected \in BOOLEAN
    /\ disconnectSeen \in BOOLEAN
    /\ cleanupSet \in BOOLEAN
    /\ retained \in BOOLEAN
    /\ timer \in {"none", "armed", "fired"}
    /\ tasksTerminated \in BOOLEAN
    /\ cleanupRequested \in BOOLEAN
    /\ released \subseteq Partitions

NoReleaseBeforeRequestAndTermination ==
    released # {} => cleanupRequested /\ tasksTerminated

RetainedPartitionsRemainAvailable == retained => released = {}

RecoveryTimerProgress == timer = "armed" ~> timer = "fired"

EventuallyRetained == <>retained

CleanupRequestReached == <>cleanupRequested

ReconnectProgress == disconnectSeen ~> connected

RequestedCleanupProgress == cleanupRequested ~> released = Partitions

SafetySpec == Init /\ [][Next]_vars

ProgressSpec ==
    SafetySpec
    /\ WF_vars(Disconnect)
    /\ WF_vars(Reconnect)
    /\ WF_vars(RetainPartitions)
    /\ WF_vars(FireCleanupTimer)
    /\ WF_vars(CompleteTaskTermination)
    /\ WF_vars(ReleasePartitions)

=============================================================================
