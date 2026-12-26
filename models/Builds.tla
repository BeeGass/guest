--------------------------------- MODULE Builds ---------------------------------
(* One source file, a part that is generated from it, and the program that is  *)
(* made from that part, with a tool like make: it makes a thing again when     *)
(* something it is made of has a later time than the thing itself. The project *)
(* here may contain the part as well, also one that is out of date, and then   *)
(* the source is the newer one here. Files here change at any time, also back  *)
(* to what they were before. The clock over there can stand still between two  *)
(* steps, because some tools look at whole seconds only. It can be set back at *)
(* any moment. A power cut can do that too, and it damages what was written    *)
(* since the last flush.                                                       *)
EXTENDS Naturals

CONSTANTS
  MaxClock, Versions,
  StampOnArrival,  \* a file gets a time from over there when it arrives, not the one it has here
  KeepOrder,       \* files keep the order of their times here: one that is newer here than one that
                   \* arrives gets a new time as well, and a later one
  AllAgain,        \* after a transfer that was broken off, all files get new times
  TimeMovesOn,     \* no file arrives in the second in which something last happened in the guest
  WaitForRun,      \* no file changes while a command is running
  StartAfresh,     \* after a power cut in the middle, everything goes, and the files come again
  NoticeSetBack,   \* so it does when the clock was set back while a command was running
  DoNotWait        \* and when it was set back since, instead of waiting until it has caught up

VARIABLES
  clock,
  here,        \* here: the version of the source, the one that the part was made from, and which of
               \* the two is newer. 0: the project does not contain the part
  there,       \* there: each thing with its time and the version of the source in it. 0: damaged
  coming,      \* the files that are still to arrive in this transfer
  whole,       \* the last transfer has come to its end
  build,       \* what the tool is doing, and the version it has read
  coarse,      \* it looks at whole seconds only
  noted,       \* on the disk: something is running, or was not flushed yet
  spoilt,      \* the next use has to start afresh
  latest,      \* the second in which something last happened in the guest
  done         \* a build has just ended, and nothing came in between

vars == <<clock, here, there, coming, whole, build, coarse, noted, spoilt, latest, done>>
Off == [step |-> "off", read |-> 0, fresh |-> FALSE]
Missing == [version |-> 0, time |-> 0]
Damaged(thing) == {thing, [thing EXCEPT !.version = 0]}

\* A time is a second and a place in it. The files that arrive get the first two places, and what
\* is built in the same second comes after them.
At(second, place) == 3 * second + place
Later(a, b) == IF coarse THEN a \div 3 > b \div 3 ELSE a > b

Init ==
  /\ clock = 1 /\ here = [source |-> 1, part |-> 0, newer |-> "source"] /\ coarse \in BOOLEAN
  /\ there = [thing \in {"source", "part", "program"} |-> Missing] /\ coming = {} /\ whole = FALSE
  /\ build = Off /\ noted = FALSE /\ spoilt = FALSE /\ latest = 0 /\ done = FALSE

Tick ==
  /\ clock < MaxClock /\ clock' = clock + 1
  /\ UNCHANGED <<here, there, coming, whole, build, coarse, noted, spoilt, latest, done>>

----------------------------------------------------------------------------
\* What changes here during a transfer counts for the next one. A tool that looks at whole seconds
\* cannot tell files apart that arrive together, so it gets no part that may be out of date.
EditHere ==
  /\ coming = {} /\ \E v \in Versions \ {here.source}:
       here' = [here EXCEPT !.source = v, !.newer = "source"]
  /\ UNCHANGED <<clock, there, coming, whole, build, coarse, noted, spoilt, latest, done>>

GenerateHere ==
  /\ ~coarse /\ coming = {} /\ here' = [here EXCEPT !.part = here.source, !.newer = "part"]
  /\ UNCHANGED <<clock, there, coming, whole, build, coarse, noted, spoilt, latest, done>>

\* Where there is no difference, nothing arrives, and nothing has to wait for the next second.
Compare ==
  LET ours == IF here.part = 0 THEN {"source"} ELSE {"source", "part"}
      differ == {f \in ours: here[f] # there[f].version}
      newer == IF KeepOrder /\ differ # {} THEN {here.newer} ELSE {} IN
  /\ ~spoilt /\ coming = {} /\ (WaitForRun => build = Off) /\ done' = FALSE
  /\ coming' = IF AllAgain /\ ~whole THEN ours ELSE differ \cup newer
  /\ whole' = (coming' = {})
  /\ IF whole' THEN UNCHANGED <<latest, noted>> ELSE
       (TimeMovesOn => clock > latest) /\ latest' = clock /\ noted' = TRUE
  /\ UNCHANGED <<clock, here, there, build, coarse, spoilt>>

Arrive ==
  /\ \E f \in coming:
       /\ \E time \in IF StampOnArrival
                      THEN {At(latest, IF KeepOrder /\ f = here.newer THEN 1 ELSE 0)}
                      ELSE At(1, 0)..At(MaxClock, 2):
            there' = [there EXCEPT ![f] = [version |-> here[f], time |-> time]]
       /\ coming' = coming \ {f}
  /\ whole' = (coming' = {})
  /\ UNCHANGED <<clock, here, build, coarse, noted, spoilt, latest, done>>

BreakOff ==
  /\ coming # {} /\ coming' = {}
  /\ UNCHANGED <<clock, here, there, whole, build, coarse, noted, spoilt, latest, done>>

----------------------------------------------------------------------------
\* A command does not have to wait for the next second, only for a clock that is not behind. It
\* can also begin after a transfer that was broken off, but then nothing is promised for it.
Start ==
  /\ build = Off /\ ~spoilt /\ there.source # Missing /\ (WaitForRun => coming = {})
  /\ TimeMovesOn => clock >= latest
  /\ build' = IF Later(there.source.time, there.part.time)
              THEN [step |-> "compile", read |-> there.source.version, fresh |-> TRUE]
              ELSE [step |-> "check", read |-> 0, fresh |-> FALSE]
  /\ latest' = clock /\ noted' = TRUE /\ done' = FALSE
  /\ UNCHANGED <<clock, here, there, coming, whole, coarse, spoilt>>

Compile ==
  /\ build.step = "compile" /\ build' = [build EXCEPT !.step = "check"] /\ latest' = clock
  /\ there' = [there EXCEPT !.part = [version |-> build.read, time |-> At(clock, 2)]]
  /\ UNCHANGED <<clock, here, coming, whole, coarse, noted, spoilt, done>>

Link ==
  /\ build.step = "check" /\ build' = Off /\ latest' = clock /\ done' = (whole /\ ~spoilt)
  /\ there' = IF Later(there.part.time, there.program.time) \/ build.fresh
              THEN [there EXCEPT !.program = [version |-> there.part.version,
                                              time |-> At(clock, 2)]]
              ELSE there
  /\ UNCHANGED <<clock, here, coming, whole, coarse, noted, spoilt>>

Interrupt ==
  /\ build # Off /\ build' = Off /\ done' = FALSE /\ latest' = clock
  /\ UNCHANGED <<clock, here, there, coming, whole, coarse, noted, spoilt>>

----------------------------------------------------------------------------
Flush ==
  /\ build = Off /\ coming = {} /\ noted /\ noted' = FALSE
  /\ UNCHANGED <<clock, here, there, coming, whole, build, coarse, spoilt, latest, done>>

SetBack ==
  /\ clock' \in 1..(clock - 1) /\ spoilt' = (spoilt \/ (NoticeSetBack /\ build # Off))
  /\ UNCHANGED <<here, there, coming, whole, build, coarse, noted, latest, done>>

PowerCut ==
  /\ build' = Off /\ coming' = {} /\ done' = FALSE /\ noted' = FALSE /\ clock' \in 1..clock
  /\ spoilt' = (spoilt \/ (StartAfresh /\ noted))
  /\ IF ~noted THEN UNCHANGED there ELSE
       \E source \in Damaged(there.source), part \in Damaged(there.part),
          program \in Damaged(there.program):
         there' = [source |-> source, part |-> part, program |-> program]
  /\ UNCHANGED <<here, whole, coarse, latest>>

Afresh ==
  /\ build = Off /\ coming = {} /\ (spoilt \/ (DoNotWait /\ clock < latest))
  /\ there' = [thing \in DOMAIN there |-> Missing] /\ whole' = FALSE /\ noted' = FALSE
  /\ spoilt' = FALSE /\ latest' = 0 /\ done' = FALSE
  /\ UNCHANGED <<clock, here, coming, build, coarse>>

Next == \/ Tick \/ EditHere \/ GenerateHere \/ Compare \/ Arrive \/ BreakOff
        \/ Start \/ Compile \/ Link \/ Interrupt
        \/ Flush \/ SetBack \/ PowerCut \/ Afresh
Spec == Init /\ [][Next]_vars

----------------------------------------------------------------------------
\* When a build has ended, the program is made of the files as they are.
NeverStale == done => there.program.version = there.source.version

\* Nobody waits longer than until the next second.
NeverStuck == build = Off /\ coming = {} => clock >= latest \/ ENABLED Afresh

\* Must break: it says that the interesting case never comes up.
NeverSeen == ~(done /\ here.newer = "source" /\ here.part \notin {0, here.source})
=================================================================================
