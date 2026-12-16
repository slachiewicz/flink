---- MODULE OperatorEventFailure ----
EXTENDS Naturals
CONSTANTS Policy, Mut, N, Restart, Faults, Tolerant
VARIABLE s
Events == 1..N
Init == s = [phase |-> 0, ev |-> [i \in Events |-> "idle"], jm |-> "running",
             rejected |-> {}, early |-> FALSE, timer |-> FALSE, connected |-> TRUE, successor |-> "absent", attempt |-> 1, cp |-> "open"]
RangeEv == {s.ev[i] : i \in Events}
Live == s.jm = "running"
Step(a,b) == s.phase = a /\ s' = [s EXCEPT !.phase = b]
TaskFails == Live /\ Step(0,1)
Publish == Step(1,2)
Cleanup == Step(2,3)
Finish == Step(3,4)
Remove == Step(4,5)
Report == (s.phase = 5 \/ (Mut = "early" /\ s.phase = 3)) /\ s.connected
          /\ s' = [s EXCEPT !.phase = 6, !.early = s.phase < 5]
Receive == s.phase = 6 /\ s.connected
           /\ s' = [s EXCEPT !.phase = 7, !.jm = IF Live THEN "app" ELSE @]
Drop == Faults /\ Step(6,8)
Disconnect == Faults /\ s.connected /\ s' = [s EXCEPT !.connected = FALSE]
Detect == Live /\ (~s.connected \/ s.phase >= 5)
          /\ s' = [s EXCEPT !.jm = "external"]
Send(i) == Live /\ s.ev[i] = "idle" /\ s' = [s EXCEPT !.ev[i] = "sent"]
Deliver(i) == s.ev[i] = "sent" /\ s.connected
              /\ (Mut # "late" \/ s.phase >= 2)
              /\ s' = [s EXCEPT !.rejected = IF s.phase > 0 THEN @ \cup {i} ELSE @, !.ev[i] = CASE s.phase = 0 -> "ack"
                                           [] s.phase = 1 -> "bare"
                                           [] s.phase < 5 -> "known"
                                           [] OTHER -> "missing"]
Timeout(i) == Faults /\ s.ev[i] = "sent" /\ s' = [s EXCEPT !.ev[i] = "rpc"]
Failed == {"bare","known"}
Errors == Failed \cup {"missing","rpc"}
Done == {"ack","lost","ignored","required","unknown"}
Handle(i) ==
 LET e == s.ev[i]
     tol == Tolerant /\ e # "rpc"
     skip == tol \/ Mut = "ignore" \/ (Mut = "unknown" /\ e = "missing")
             \/ (Policy = "SUPPRESS_FAILED" /\ e \in Failed)
     defer == Policy = "DEFERRED_FAILOVER" /\ e \in Failed
     cause == IF ((Policy = "PROPAGATE_CAUSE" /\ e = "known") \/ (Policy = "ORDERED" /\ e \in Failed)) /\ Mut # "strip"
              THEN "app" ELSE IF e \in Failed THEN "mask" ELSE "external"
 IN /\ e \in Errors
    /\ s' = [s EXCEPT !.ev[i] = CASE Mut = "ack" /\ ~tol -> "ack"
                                  [] tol -> "ignored"
                                  [] e = "missing" -> "unknown"
                                  [] e \in Failed -> "required"
                                  [] OTHER -> "lost",
                      !.jm = IF Live /\ ~skip /\ ~defer THEN cause ELSE @,
                      !.successor = IF s.attempt = 2 /\ Mut = "stale" /\ ~tol THEN "failed" ELSE @,
                      !.timer = @ \/ (Live /\ ~skip /\ defer)]
Expire == Live /\ s.timer /\ Mut # "noTimer" /\ s' = [s EXCEPT !.jm = "mask"]
Recover == Restart /\ ~Live /\ s.attempt = 1 /\ s' = [s EXCEPT !.attempt = 2, !.successor = "running"]
Snapshot == s.cp = "open" /\ RangeEv \subseteq (Errors \cup {"sent"})
            /\ s' = [s EXCEPT !.cp = "waiting"]
Checkpoint == s.cp = "waiting" /\ RangeEv \subseteq Done
              /\ s' = [s EXCEPT !.cp = IF Mut = "cp" \/ RangeEv \subseteq {"ack","ignored"}
                                        THEN "complete" ELSE "abort"]
Event(i) == Deliver(i) \/ Timeout(i) \/ Handle(i)
Next == TaskFails \/ Publish \/ Cleanup \/ Finish \/ Remove \/ Report \/ Receive
        \/ Drop \/ Disconnect \/ Detect \/ Expire \/ Recover \/ Snapshot \/ Checkpoint
        \/ (\E i \in Events : Send(i) \/ Event(i))
Spec == Init /\ [][Next]_s /\ WF_s(Publish) /\ WF_s(Cleanup)
        /\ (Mut # "clean" \/ WF_s(Finish)) /\ WF_s(Remove) /\ WF_s(Report)
        /\ WF_s(Receive) /\ WF_s(Detect) /\ WF_s(Expire) /\ WF_s(Recover)
        /\ WF_s(Checkpoint)
        /\ (\A i \in Events : IF Mut = "strong" THEN SF_s(Event(i))
                              ELSE Mut = "unfair" \/ WF_s(Event(i)))
TypeOK == s \in [phase:0..8,ev:[Events -> Done \cup Errors \cup {"sent","idle"}],
                 jm:{"running","app","mask","external"},rejected:SUBSET Events,early:BOOLEAN,timer:BOOLEAN,
                 connected:BOOLEAN,successor:{"absent","running","failed"},attempt:1..2,cp:{"open","waiting","complete","abort"}]
Safe == TypeOK /\ s.successor # "failed" /\ (s.attempt = 2 => Restart /\ ~Live)
        /\ ~s.early /\ (\A i \in s.rejected : s.ev[i] # "ack") /\ (s.cp = "complete" => RangeEv \subseteq {"ack","ignored"})
        /\ ("unknown" \in RangeEv => ~Live)
        /\ (Tolerant => s.jm # "mask")
Cause == s.jm # "mask"
PublishedCause == [][(\A i \in Events : (s.ev[i] = "known" /\ s'.ev[i] = "required" /\ Live) => s'.jm # "mask")]_s
NoWaiting == s.cp # "waiting"
NoLate == ~(s.attempt = 2 /\ "known" \in RangeEv)
NoAck == ~("ack" \in RangeEv)
NoAbort == s.cp # "abort"
NoComplete == s.cp # "complete"
Recognition == ("required" \in RangeEv) ~> ~Live
General == (s.phase > 0) ~> ~Live
Progress == ((s.phase = 6) ~> (s.phase # 6 \/ ~s.connected))
            /\ ((Restart /\ ~Live) ~> (s.attempt = 2))
            /\ (\A i \in Events : (s.ev[i] # "idle") ~> (s.ev[i] \in Done))
NoGap == ~("bare" \in RangeEv /\ Live)
NoBlock == ~(s.phase = 3 /\ Live /\ "required" \in RangeEv)
NoDrop == s.phase # 8
NoRecovery == s.attempt # 2
NoPending == s.phase # 6
====
