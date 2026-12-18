--------------------------- MODULE CheckpointAbortLateAck ---------------------------
EXTENDS FiniteSets, TLC

CONSTANTS Tasks, IgnoreLateAck, HasSubtaskState
ASSUME Tasks # {} /\ IgnoreLateAck \in BOOLEAN /\ HasSubtaskState \in BOOLEAN

VARIABLES status, acked, inFlight, sharedStateRegistered, timedOut, abortObserved
vars == <<status, acked, inFlight, sharedStateRegistered, timedOut, abortObserved>>

Init ==
    /\ status = "idle"
    /\ acked = {}
    /\ inFlight = {}
    /\ sharedStateRegistered = {}
    /\ timedOut = FALSE
    /\ abortObserved = FALSE

StartCheckpoint ==
    /\ status = "idle"
    /\ status' = "pending"
    /\ UNCHANGED <<acked, inFlight, sharedStateRegistered, timedOut, abortObserved>>

SendAck(task) ==
    /\ status = "pending"
    /\ task \in Tasks
    /\ task \notin acked
    /\ task \notin inFlight
    /\ inFlight' = inFlight \cup {task}
    /\ UNCHANGED <<status, acked, sharedStateRegistered, timedOut, abortObserved>>

ReceiveAck(task) ==
    /\ task \in inFlight
    /\ inFlight' = inFlight \ {task}
    /\ sharedStateRegistered' =
          IF HasSubtaskState THEN sharedStateRegistered \cup {task}
          ELSE sharedStateRegistered
    /\ IF status = "pending" \/ ~IgnoreLateAck
          THEN
            /\ acked' = acked \cup {task}
            /\ status' = IF acked \cup {task} = Tasks THEN "completed" ELSE status
          ELSE
            /\ acked' = acked
            /\ status' = status
    /\ UNCHANGED <<timedOut, abortObserved>>

Abort ==
    /\ status = "pending"
    /\ status' = "aborted"
    /\ abortObserved' = TRUE
    /\ UNCHANGED <<acked, inFlight, sharedStateRegistered, timedOut>>

TimeoutAbort ==
    /\ status = "pending"
    /\ status' = "aborted"
    /\ timedOut' = TRUE
    /\ abortObserved' = TRUE
    /\ UNCHANGED <<acked, inFlight, sharedStateRegistered>>

Next ==
    StartCheckpoint
    \/ Abort
    \/ TimeoutAbort
    \/ \E task \in Tasks : SendAck(task) \/ ReceiveAck(task)

TypeOK ==
    /\ status \in {"idle", "pending", "aborted", "completed"}
    /\ acked \subseteq Tasks
    /\ inFlight \subseteq Tasks
    /\ sharedStateRegistered \subseteq Tasks
    /\ timedOut \in BOOLEAN
    /\ abortObserved \in BOOLEAN

CompletedRequiresAllAcks == status = "completed" => acked = Tasks
AbortedNeverCompletes == abortObserved => status # "completed"
NoLateAckWitness == ~(abortObserved /\ sharedStateRegistered # {})
PendingEventuallySettles == status = "pending" ~> status \in {"aborted", "completed"}

SafetySpec == Init /\ [][Next]_vars
ProgressSpec == SafetySpec /\ WF_vars(TimeoutAbort)

=============================================================================
