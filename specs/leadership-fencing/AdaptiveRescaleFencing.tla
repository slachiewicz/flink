--------------------------- MODULE AdaptiveRescaleFencing ---------------------------
EXTENDS Naturals, TLC

CONSTANTS CheckLeaderTerm, CheckStateIdentity, ForceCallbackAfterHandoff,
          RequireRescaleBeforeHandoff, QueueBeforeRescale,
          RequireRescaleBeforeCallback, AllowLeadershipHandoff
ASSUME CheckLeaderTerm \in BOOLEAN /\ CheckStateIdentity \in BOOLEAN
    /\ ForceCallbackAfterHandoff \in BOOLEAN
    /\ RequireRescaleBeforeHandoff \in BOOLEAN
    /\ QueueBeforeRescale \in BOOLEAN
    /\ RequireRescaleBeforeCallback \in BOOLEAN
    /\ AllowLeadershipHandoff \in BOOLEAN

VARIABLES leaderTerm, activeTerm, stateIdentity, ownerClosed, callbackPending,
          callbackQueued, callbackTerm, callbackState, callbackEffects,
          effectTerm, effectState, callbackIgnored
vars == <<leaderTerm, activeTerm, stateIdentity, ownerClosed, callbackPending,
          callbackQueued, callbackTerm, callbackState, callbackEffects,
          effectTerm, effectState, callbackIgnored>>

Init ==
    /\ leaderTerm = 1
    /\ activeTerm = 1
    /\ stateIdentity = 1
    /\ ownerClosed = FALSE
    /\ callbackPending = FALSE
    /\ callbackQueued = FALSE
    /\ callbackTerm = 0
    /\ callbackState = 0
    /\ callbackEffects = 0
    /\ effectTerm = 0
    /\ effectState = 0
    /\ callbackIgnored = FALSE

QueueRescaleCallback ==
    /\ activeTerm = 1
    /\ ~ownerClosed
    /\ ~callbackPending
    /\ ~callbackQueued
    /\ (~QueueBeforeRescale \/ stateIdentity = 1)
    /\ callbackPending' = TRUE
    /\ callbackQueued' = TRUE
    /\ callbackTerm' = activeTerm
    /\ callbackState' = stateIdentity
    /\ UNCHANGED <<leaderTerm, activeTerm, stateIdentity, ownerClosed,
                   callbackEffects, effectTerm, effectState, callbackIgnored>>

AdaptiveStateTransition ==
    /\ activeTerm = 1
    /\ ~ownerClosed
    /\ stateIdentity = 1
    /\ (~QueueBeforeRescale \/ callbackQueued)
    /\ stateIdentity' = 2
    /\ UNCHANGED <<leaderTerm, activeTerm, ownerClosed, callbackPending,
                   callbackQueued, callbackTerm, callbackState, callbackEffects,
                   effectTerm, effectState, callbackIgnored>>

RevokeAndCloseOldLeader ==
    /\ leaderTerm = 1
    /\ activeTerm = 1
    /\ AllowLeadershipHandoff
    /\ (~ForceCallbackAfterHandoff \/ callbackQueued)
    /\ (~RequireRescaleBeforeHandoff \/ stateIdentity = 2)
    /\ leaderTerm' = 2
    /\ activeTerm' = 0
    /\ ownerClosed' = TRUE
    /\ stateIdentity' = 0
    /\ UNCHANGED <<callbackPending, callbackTerm, callbackState,
                   callbackQueued, callbackEffects, effectTerm, effectState,
                   callbackIgnored>>

GrantNewLeader ==
    /\ leaderTerm = 2
    /\ activeTerm = 0
    /\ activeTerm' = 2
    /\ ownerClosed' = FALSE
    /\ stateIdentity' = 3
    /\ UNCHANGED <<leaderTerm, callbackPending, callbackTerm, callbackState,
                   callbackQueued, callbackEffects, effectTerm, effectState,
                   callbackIgnored>>

FireCallback ==
    /\ callbackPending
    /\ (~ForceCallbackAfterHandoff \/ activeTerm = 2)
    /\ (~RequireRescaleBeforeCallback \/ stateIdentity = 2)
    /\ callbackPending' = FALSE
    /\ LET leaderCurrent == ~CheckLeaderTerm \/ callbackTerm = activeTerm
           stateCurrent == ~CheckStateIdentity \/ callbackState = stateIdentity
           ownerActive == ~ownerClosed /\ activeTerm # 0
       IN
          /\ IF leaderCurrent /\ stateCurrent /\ ownerActive
                THEN
                  /\ callbackEffects' = callbackEffects + 1
                  /\ effectTerm' = activeTerm
                  /\ effectState' = stateIdentity
                  /\ callbackIgnored' = callbackIgnored
                ELSE
                  /\ callbackEffects' = callbackEffects
                  /\ effectTerm' = effectTerm
                  /\ effectState' = effectState
                  /\ callbackIgnored' = TRUE
    /\ UNCHANGED <<leaderTerm, activeTerm, stateIdentity, ownerClosed,
                   callbackTerm, callbackState, callbackQueued>>

Next ==
    QueueRescaleCallback
    \/ AdaptiveStateTransition
    \/ RevokeAndCloseOldLeader
    \/ GrantNewLeader
    \/ FireCallback

TypeOK ==
    /\ leaderTerm \in 1..2
    /\ activeTerm \in {0, 1, 2}
    /\ stateIdentity \in 0..3
    /\ ownerClosed \in BOOLEAN
    /\ callbackPending \in BOOLEAN
    /\ callbackQueued \in BOOLEAN
    /\ callbackTerm \in 0..2
    /\ callbackState \in 0..3
    /\ callbackEffects \in 0..1
    /\ effectTerm \in 0..2
    /\ effectState \in 0..3
    /\ callbackIgnored \in BOOLEAN

CallbackAppliedOnlyToCapturedContext ==
    callbackEffects > 0 => effectTerm = callbackTerm /\ effectState = callbackState
CallbackDroppedAfterHandoff ==
    <> (callbackIgnored /\ activeTerm = 2 /\ callbackTerm = 1)
CallbackDroppedAfterRescale ==
    <> (callbackIgnored /\ activeTerm = 1 /\ stateIdentity = 2)
PendingCallbackResolves == callbackPending ~> ~callbackPending

SafetySpec == Init /\ [][Next]_vars
ProgressSpec ==
    SafetySpec
    /\ WF_vars(QueueRescaleCallback)
    /\ WF_vars(AdaptiveStateTransition)
    /\ WF_vars(RevokeAndCloseOldLeader)
    /\ WF_vars(GrantNewLeader)
    /\ WF_vars(FireCallback)

=============================================================================
