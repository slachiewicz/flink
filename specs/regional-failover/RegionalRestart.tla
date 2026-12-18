--------------------------- MODULE RegionalRestart ---------------------------
EXTENDS FiniteSets, TLC

CONSTANTS Regions, Producer, FailedRegion, Downstream, EnforceInputAvailability
ASSUME Regions = {Producer, FailedRegion, Downstream}
    /\ Cardinality(Regions) = 3
    /\ EnforceInputAvailability \in BOOLEAN

VARIABLES todo, visited, phase, available, restartState, restartSet
vars == <<todo, visited, phase, available, restartState, restartSet>>

InputOf(r) ==
    IF r = FailedRegion THEN {<<Producer, FailedRegion>>}
    ELSE IF r = Downstream THEN {<<FailedRegion, Downstream>>} ELSE {}

ConsumersOf(r) ==
    IF r = Producer THEN {FailedRegion}
    ELSE IF r = FailedRegion THEN {Downstream} ELSE {}

Init ==
    /\ todo = {}
    /\ visited = {}
    /\ phase = "running"
    /\ available = {<<Producer, FailedRegion>>, <<FailedRegion, Downstream>>}
    /\ restartState = [r \in Regions |-> "untouched"]
    /\ restartSet = {}

FailPartitionConsumer ==
    /\ phase = "running"
    /\ phase' = "discovering"
    /\ todo' = {FailedRegion}
    /\ available' = {}
    /\ UNCHANGED <<visited, restartState, restartSet>>

VisitRegion(region) ==
    /\ phase = "discovering"
    /\ region \in todo
    /\ LET missingProducers ==
               {src \in Regions : <<src, region>> \in InputOf(region)
                                      /\ <<src, region>> \notin available}
           newRegions == (ConsumersOf(region) \cup missingProducers) \ visited
       IN
          /\ todo' = (todo \ {region}) \cup newRegions
          /\ visited' = visited \cup {region}
    /\ UNCHANGED <<phase, available, restartState, restartSet>>

StartRestart ==
    /\ phase = "discovering"
    /\ todo = {}
    /\ visited = Regions
    /\ phase' = "restarting"
    /\ restartSet' = visited
    /\ restartState' = [r \in Regions |-> IF r \in visited THEN "created" ELSE "untouched"]
    /\ UNCHANGED <<todo, visited, available>>

RestartRegion(region) ==
    /\ phase = "restarting"
    /\ region \in restartSet
    /\ restartState[region] = "created"
    /\ ( ~EnforceInputAvailability
         \/ InputOf(region) \subseteq available )
    /\ restartState' = [restartState EXCEPT ![region] = "running"]
    /\ IF region = Producer
          THEN available' = available \cup {<<Producer, FailedRegion>>}
          ELSE IF region = FailedRegion
                  THEN available' = available \cup {<<FailedRegion, Downstream>>}
                  ELSE UNCHANGED available
    /\ UNCHANGED <<todo, visited, phase, restartSet>>

RestartProducer == RestartRegion(Producer)
RestartFailed == RestartRegion(FailedRegion)
RestartDownstream == RestartRegion(Downstream)

FinishRecovery ==
    /\ phase = "restarting"
    /\ \A r \in restartSet : restartState[r] = "running"
    /\ phase' = "recovered"
    /\ UNCHANGED <<todo, visited, available, restartState, restartSet>>

Next ==
    FailPartitionConsumer
    \/ \E region \in Regions : VisitRegion(region)
    \/ StartRestart
    \/ RestartProducer
    \/ RestartFailed
    \/ RestartDownstream
    \/ FinishRecovery

TypeOK ==
    /\ todo \subseteq Regions
    /\ visited \subseteq Regions
    /\ phase \in {"running", "discovering", "restarting", "recovered"}
    /\ available \subseteq {<<Producer, FailedRegion>>, <<FailedRegion, Downstream>>}
    /\ restartState \in [Regions -> {"untouched", "created", "running"}]
    /\ restartSet \subseteq Regions

AllDependentRegionsRestarted ==
    phase = "recovered" => restartSet = Regions
RestartedRegionsHaveAvailableInputs ==
    \A r \in Regions : restartState[r] = "running" => InputOf(r) \subseteq available
FullClosureReachable == <> (phase = "restarting" /\ restartSet = Regions)
RecoveryProgress == phase = "restarting" ~> phase = "recovered"

SafetySpec == Init /\ [][Next]_vars
ProgressSpec ==
    SafetySpec
    /\ WF_vars(FailPartitionConsumer)
    /\ WF_vars(VisitRegion(Producer))
    /\ WF_vars(VisitRegion(FailedRegion))
    /\ WF_vars(VisitRegion(Downstream))
    /\ WF_vars(StartRestart)
    /\ WF_vars(RestartProducer)
    /\ WF_vars(RestartFailed)
    /\ WF_vars(RestartDownstream)
    /\ WF_vars(FinishRecovery)

=============================================================================
