--------------------------- MODULE AttemptFencing ---------------------------
EXTENDS FiniteSets, TLC

CONSTANTS Attempts, OldAttempt, NewAttempt, FenceRegisteredAttempt
ASSUME Attempts = {OldAttempt, NewAttempt}
    /\ OldAttempt # NewAttempt /\ FenceRegisteredAttempt \in BOOLEAN

VARIABLES currentAttempt, registered, states, delayedFailure, schedulerSawFailure,
          failedBy, oldResponseSeen
vars == <<currentAttempt, registered, states, delayedFailure, schedulerSawFailure,
          failedBy, oldResponseSeen>>

Init ==
    /\ currentAttempt = OldAttempt
    /\ registered = {OldAttempt}
    /\ states = [a \in Attempts |-> IF a = OldAttempt THEN "running" ELSE "absent"]
    /\ delayedFailure = FALSE
    /\ schedulerSawFailure = FALSE
    /\ failedBy = [a \in Attempts |-> "none"]
    /\ oldResponseSeen = FALSE

FailLocally ==
    /\ currentAttempt = OldAttempt
    /\ states[OldAttempt] = "running"
    /\ states' = [states EXCEPT ![OldAttempt] = "failed"]
    /\ delayedFailure' = TRUE
    /\ failedBy' = [failedBy EXCEPT ![OldAttempt] = OldAttempt]
    /\ UNCHANGED <<currentAttempt, registered, schedulerSawFailure, oldResponseSeen>>

ObserveFailureIndependently ==
    /\ states[OldAttempt] = "failed"
    /\ ~schedulerSawFailure
    /\ schedulerSawFailure' = TRUE
    /\ UNCHANGED <<currentAttempt, registered, states, delayedFailure, failedBy,
                   oldResponseSeen>>

InstallSuccessor ==
    /\ schedulerSawFailure
    /\ currentAttempt = OldAttempt
    /\ states[OldAttempt] = "failed"
    /\ currentAttempt' = NewAttempt
    /\ registered' = {NewAttempt}
    /\ states' = [states EXCEPT ![NewAttempt] = "running"]
    /\ UNCHANGED <<delayedFailure, schedulerSawFailure, failedBy, oldResponseSeen>>

ReceiveOldFailure ==
    /\ delayedFailure
    /\ currentAttempt = NewAttempt
    /\ delayedFailure' = FALSE
    /\ oldResponseSeen' = TRUE
    /\ IF ~FenceRegisteredAttempt \/ OldAttempt \in registered
          THEN
            /\ states' = [states EXCEPT ![currentAttempt] = "failed"]
            /\ failedBy' = [failedBy EXCEPT ![currentAttempt] = OldAttempt]
          ELSE
            /\ UNCHANGED <<states, failedBy>>
    /\ UNCHANGED <<currentAttempt, registered, schedulerSawFailure>>

FailSuccessorIndependently ==
    /\ currentAttempt = NewAttempt
    /\ states[NewAttempt] = "running"
    /\ states' = [states EXCEPT ![NewAttempt] = "failed"]
    /\ failedBy' = [failedBy EXCEPT ![NewAttempt] = NewAttempt]
    /\ UNCHANGED <<currentAttempt, registered, delayedFailure,
                   schedulerSawFailure, oldResponseSeen>>

Next ==
    FailLocally
    \/ ObserveFailureIndependently
    \/ InstallSuccessor
    \/ ReceiveOldFailure
    \/ FailSuccessorIndependently

TypeOK ==
    /\ currentAttempt \in Attempts
    /\ registered \subseteq Attempts
    /\ states \in [Attempts -> {"absent", "running", "failed"}]
    /\ delayedFailure \in BOOLEAN
    /\ schedulerSawFailure \in BOOLEAN
    /\ failedBy \in [Attempts -> {"none", "old", "successor"}]
    /\ oldResponseSeen \in BOOLEAN

OldResponseCannotFailSuccessor ==
    (oldResponseSeen /\ currentAttempt = NewAttempt /\ failedBy[NewAttempt] # NewAttempt)
        => states[NewAttempt] = "running"
SuccessorFailureHasCurrentCause ==
    states[NewAttempt] = "failed" => failedBy[NewAttempt] = NewAttempt
NoOldResponseReachabilityWitness == ~oldResponseSeen
DelayedResponseEventuallyProcessed ==
    (currentAttempt = NewAttempt /\ delayedFailure) ~> ~delayedFailure

Spec == Init /\ [][Next]_vars
ProgressSpec ==
    Spec
    /\ WF_vars(ObserveFailureIndependently)
    /\ WF_vars(InstallSuccessor)
    /\ WF_vars(ReceiveOldFailure)

=============================================================================
