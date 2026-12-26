---------------------------------- MODULE Run -----------------------------------
(* One guest and the commands that run in it. A request to start one comes     *)
(* over a connection that can break just before the answer, and is then sent   *)
(* again. It is worked on by a program that does not depend on the connection. *)
(* The guest has a disk of its own, which is a file there, and is attached     *)
(* while something runs. Both machines can lose their power, and any program   *)
(* can be killed.                                                              *)
EXTENDS Naturals, FiniteSets, TLC

CONSTANTS
  Runs, Workers, None,
  Cuts,             \* how often something fails: the power on either side, or a program
  Endless,          \* it fails as often as it likes, and nobody counts
  Once,             \* the guest goes by itself when its command has ended
  Remember,         \* there, a run is not started again, also when its record is gone already
  OnlyThisList,     \* a request names the list of started runs for which it was made, and starts
                    \* nothing when that list is gone
  JoinUnderLock,    \* joining the container, putting the disk away and removing the guest exclude
                    \* each other
  MarkInUse,        \* the disk of a guest carries a mark as long as it is attached
  LookBeforeAttach, \* the mark is read before the disk is attached, because that takes it away
  FlushThenClear,   \* the mark goes only when everything in it is safely on the machine's disk
  WriteOutFirst,    \* everything is written while the disk is attached, not while it is detached
  TakeOver,         \* a run that comes before that takes the disk over as it is
  CountCut,         \* a run that did not end by itself gets a result that says so
  SaveFirst,        \* here, a result is on the disk before it is shown
  KeepUntilSaved,   \* there, a result goes only when it is safe here
  AWeekAtMost       \* or when this machine has not come back for a week

VARIABLES
  work,     \* there: what each worker is busy with
  place,    \* there: no guest, or one whose disk is put away, or attached, or being detached
            \* ("leaving"), or whose container is up
  inside,   \* there: the runs in the container
  lock,
  seen,     \* there, in memory: the list of runs that were started
  run,      \* there, on the disk: what is known of each run
  files,    \* there: what is installed in the guest. "unsafe" is not on the machine's disk yet
  mark,     \* there, on the disk
  up,       \* there: the machine runs
  asked,    \* here: whether a run was asked for, and what became of the list there since:
            \* it is still the same, the power took it ("before"), or the last guest did ("gone")
  got,      \* here, in memory: the result
  saved,    \* here, on the disk
  shown,    \* what the user was told
  away,     \* this machine does not come back
  starts,   \* how often the command was really started
  lost,     \* a command was started where nothing was left to start it in
  hit,      \* the power failed while the disk of the guest was attached
  wasted,   \* a guest began afresh although that had not happened
  fails

there == <<work, place, inside, lock, seen, run, files, mark, up>>
here == <<asked, got, saved, shown, away>>
history == <<starts, lost, hit, wasted, fails>>
vars == <<there, here, history>>
Free == [step |-> "free", run |-> None, sees |-> "nothing"]

Init ==
  /\ work = [w \in Workers |-> Free] /\ place = "none" /\ inside = {} /\ lock = None /\ seen = {}
  /\ run = [r \in Runs |-> "unknown"] /\ files = "good" /\ mark = FALSE /\ up = TRUE
  /\ asked = [r \in Runs |-> "never"] /\ got = [r \in Runs |-> None] /\ saved = got /\ shown = got
  /\ away = FALSE /\ starts = [r \in Runs |-> 0]
  /\ lost = FALSE /\ hit = FALSE /\ wasted = FALSE /\ fails = 0

----------------------------------------------------------------------------
\* As long as nothing is known of a run here, its request can be sent again. It keeps
\* saying for which list of started runs it was made.
Send(w, r) ==
  /\ up /\ ~away /\ work[w] = Free /\ got[r] = None /\ saved[r] = None
  /\ work' = [work EXCEPT ![w] = [step |-> "asked", run |-> r, sees |-> "nothing"]]
  /\ asked' = [asked EXCEPT ![r] = IF @ = "never" THEN "now" ELSE @]
  /\ UNCHANGED <<place, inside, lock, seen, run, files, mark, up, got, saved, shown, away>>
  /\ UNCHANGED history

\* Nobody can attach a disk that is being detached.
Look(w) ==
  LET r == work[w].run IN
  /\ work[w].step = "asked" /\ (JoinUnderLock => lock = None) /\ place # "leaving"
  /\ IF run[r] # "unknown" \/ (Remember /\ r \in seen)
     THEN work' = [work EXCEPT ![w] = Free] /\ UNCHANGED <<lock, run>>
     ELSE IF OnlyThisList /\ asked[r] = "before"
     THEN work' = [work EXCEPT ![w] = Free] /\ run' = [run EXCEPT ![r] = "cut"] /\ UNCHANGED lock
     ELSE IF OnlyThisList /\ asked[r] = "gone"
     THEN work' = [work EXCEPT ![w] = Free] /\ UNCHANGED <<lock, run>>
     ELSE /\ work' = [work EXCEPT ![w].step = "looked", ![w].sees = place]
          /\ lock' = (IF JoinUnderLock THEN w ELSE None) /\ UNCHANGED run
  /\ UNCHANGED <<place, inside, seen, files, mark, up, here, history>>

\* A disk that was put away and still carries its mark was attached when the power failed. Then the
\* guest gets a new one, and what was installed is installed again. Attaching a disk repairs what is
\* on it and takes the mark away, so whoever looks for the mark only then finds none.
Begin(w) ==
  LET r == work[w].run
      sees == work[w].sees
      afresh == sees = "none" \/ (sees = "away" /\ mark /\ LookBeforeAttach) IN
  /\ work[w].step = "looked" /\ work' = [work EXCEPT ![w].step = "begun"]
  /\ run' = [run EXCEPT ![r] = "begun"] /\ seen' = seen \cup {r}
  /\ lost' = (lost \/ (sees # "none" /\ place = "none"))
  /\ place' = (IF sees = "up" THEN place ELSE "up") /\ mark' = MarkInUse
  /\ files' = IF afresh THEN "good"
              ELSE IF sees = "attached" /\ ~TakeOver THEN "damaged"  \* it was attached twice
              ELSE files
  /\ wasted' = (wasted \/ (afresh /\ sees # "none" /\ ~hit)) /\ hit' = (hit /\ ~afresh)
  /\ UNCHANGED <<inside, lock, up, here, starts, fails>>

Launch(w) ==
  LET r == work[w].run IN
  /\ work[w].step = "begun" /\ work' = [work EXCEPT ![w] = Free] /\ lock' = None
  /\ lost' = (lost \/ place # "up") /\ starts' = [starts EXCEPT ![r] = @ + 1]
  /\ inside' = inside \cup {r} /\ files' = IF files = "good" THEN "unsafe" ELSE files
  /\ UNCHANGED <<place, seen, run, mark, up, here, hit, wasted, fails>>

----------------------------------------------------------------------------
\* There: a command ends, the container ends after the last one, and its disk is put away.
End(r) ==
  /\ r \in inside /\ inside' = inside \ {r} /\ run' = [run EXCEPT ![r] = "ended"]
  /\ UNCHANGED <<work, place, lock, seen, files, mark, up, here, history>>

EndContainer ==
  /\ place = "up" /\ inside = {} /\ (JoinUnderLock => lock = None) /\ place' = "attached"
  /\ UNCHANGED <<work, inside, lock, seen, run, files, mark, up, here, history>>

CatchUp ==
  /\ place \in {"attached", "leaving"} /\ files = "unsafe" /\ files' = "good"
  /\ UNCHANGED <<work, place, inside, lock, seen, run, mark, up, here, history>>

\* The kernel writes what is still missing when a disk is detached, however long that takes.
Detach ==
  /\ ~WriteOutFirst /\ place = "attached" /\ lock = None /\ files = "unsafe" /\ place' = "leaving"
  /\ UNCHANGED <<work, inside, lock, seen, run, files, mark, up, here, history>>

PutAway ==
  /\ place \in {"attached", "leaving"} /\ lock = None /\ (FlushThenClear => files = "good")
  /\ place' = "away" /\ mark' = FALSE
  /\ UNCHANGED <<work, inside, lock, seen, run, files, up, here, history>>

\* With --once at once, else when the time given with --for is over, or with `done`.
Go ==
  /\ up /\ place \in {"away", "attached"} /\ (JoinUnderLock => lock = None)
  /\ place' = "none" /\ files' = "good" /\ mark' = FALSE /\ hit' = FALSE
  /\ UNCHANGED <<work, inside, lock, seen, run, up, here, starts, lost, wasted, fails>>

\* The list is in memory and belongs to the guest, so it goes with it when no result is waiting
\* any more. A repeated request can still be on its way.
TakeList ==
  /\ up /\ place = "none" /\ lock = None /\ seen # {} /\ \A r \in Runs: run[r] = "unknown"
  /\ seen' = {} /\ asked' = [r \in Runs |-> IF asked[r] = "now" THEN "gone" ELSE asked[r]]
  /\ UNCHANGED <<work, place, inside, lock, run, files, mark, up, got, saved, shown, away>>
  /\ UNCHANGED history

----------------------------------------------------------------------------
\* Here: a result is fetched, saved and shown, and then it goes over there. When
\* this machine does not come back, it goes after a week.
Fetch(r) ==
  /\ up /\ ~away /\ run[r] \in {"ended", "cut"} /\ got[r] = None
  /\ got' = [got EXCEPT ![r] = run[r]]
  /\ UNCHANGED <<there, asked, saved, shown, away, history>>

Save(r) ==
  /\ ~away /\ got[r] # None /\ saved[r] = None /\ saved' = [saved EXCEPT ![r] = got[r]]
  /\ UNCHANGED <<there, asked, got, shown, away, history>>

Show(r) ==
  /\ ~away /\ got[r] # None /\ shown[r] = None /\ (SaveFirst => saved[r] # None)
  /\ shown' = [shown EXCEPT ![r] = got[r]]
  /\ UNCHANGED <<there, asked, got, saved, away, history>>

Drop(r) ==
  /\ up /\ run[r] \in {"ended", "cut"}
  /\ (AWeekAtMost /\ away) \/ (got[r] # None /\ (KeepUntilSaved => saved[r] # None))
  /\ run' = [run EXCEPT ![r] = "unknown"]
  /\ seen' = seen \cup {r}     \* a repeated request may still be waiting
  /\ UNCHANGED <<work, place, inside, lock, files, mark, up, here, history>>

----------------------------------------------------------------------------
Fail == IF Endless THEN UNCHANGED fails ELSE fails < Cuts /\ fails' = fails + 1
Result(r) == IF CountCut THEN "cut" ELSE run[r]

KillRun(r) ==
  /\ Fail /\ r \in inside /\ inside' = inside \ {r} /\ run' = [run EXCEPT ![r] = Result(r)]
  /\ UNCHANGED <<work, place, lock, seen, files, mark, up, here, starts, lost, hit, wasted>>

KillWorker(w) ==
  LET r == work[w].run IN
  /\ Fail /\ work[w] # Free /\ work' = [work EXCEPT ![w] = Free]
  /\ lock' = IF lock = w THEN None ELSE lock
  /\ run' = IF work[w].step = "begun" THEN [run EXCEPT ![r] = Result(r)] ELSE run
  /\ UNCHANGED <<place, inside, seen, files, mark, up, here, starts, lost, hit, wasted>>

\* What was written about a run a moment ago may or may not be on the disk. A record that
\* had just been deleted may be back.
Found(r) ==
  {run[r], "unknown"}
    \cup (IF run[r] = "unknown" THEN {} ELSE {"begun"})
    \cup (IF run[r] = "unknown" /\ r \in seen THEN {"ended", "cut"} ELSE {})

PowerCutThere ==
  /\ Fail /\ up /\ up' = FALSE
  /\ work' = [w \in Workers |-> Free] /\ inside' = {} /\ lock' = None /\ seen' = {}
  /\ place' = (IF place = "none" THEN "none" ELSE "away")
  /\ hit' = (hit \/ place \in {"attached", "leaving", "up"})
  /\ files' = IF files = "unsafe" THEN "damaged" ELSE files
  /\ \E back \in [Runs -> {"unknown", "begun", "ended", "cut"}]:
       (\A r \in Runs: back[r] \in Found(r)) /\ run' = back
  /\ asked' = [r \in Runs |-> IF asked[r] = "now" THEN "before" ELSE asked[r]]
  /\ UNCHANGED <<mark, got, saved, shown, away, starts, lost, wasted>>

StartThere ==
  /\ ~up /\ up' = TRUE
  /\ run' = [r \in Runs |-> IF run[r] = "begun" THEN Result(r) ELSE run[r]]
  /\ UNCHANGED <<work, place, inside, lock, seen, files, mark, here, history>>

PowerCutHere ==
  /\ Fail /\ got' = saved
  /\ UNCHANGED <<there, asked, saved, shown, away, starts, lost, hit, wasted>>

Leave ==
  /\ ~away /\ away' = TRUE
  /\ UNCHANGED <<there, asked, got, saved, shown, history>>

----------------------------------------------------------------------------
Steps(w) == Look(w) \/ Begin(w) \/ Launch(w)
Answer(r) == Fetch(r) \/ Save(r) \/ Show(r)
AskAgain(r) == asked[r] # "never" /\ \E w \in Workers: Send(w, r)
Next ==
  \/ \E w \in Workers: Steps(w) \/ KillWorker(w) \/ \E r \in Runs: Send(w, r)
  \/ \E r \in Runs: End(r) \/ Answer(r) \/ Drop(r) \/ KillRun(r)
  \/ EndContainer \/ CatchUp \/ Detach \/ PutAway \/ Go \/ TakeList
  \/ PowerCutThere \/ StartThere \/ PowerCutHere \/ Leave

\* What is ready to happen does happen. Nobody promises that a guest without --once goes.
Spec ==
  /\ Init /\ [][Next]_vars
  /\ \A w \in Workers: SF_vars(Steps(w))
  /\ \A r \in Runs: /\ WF_vars(End(r)) /\ WF_vars(Answer(r)) /\ WF_vars(Drop(r))
                    /\ SF_vars(AskAgain(r))
  /\ WF_vars(EndContainer) /\ WF_vars(CatchUp) /\ WF_vars(PutAway) /\ WF_vars(StartThere)
  /\ Once => WF_vars(Go)

----------------------------------------------------------------------------
AtMostOnce == \A r \in Runs: starts[r] <= 1
NeverStranded == ~lost
NeverOnDamagedFiles == inside # {} => files # "damaged"

\* What was installed is installed again only when the power failed in the middle.
NeverForNothing == ~wasted

\* No command waits until the files of the one before it are written.
NeverKeptWaiting == place = "leaving" => \A w \in Workers: work[w].step # "asked"

\* What the user was told is on record here, and it stays what it was.
SaidIsTrue ==
  \A r \in Runs: shown[r] # None => got[r] \in {None, shown[r]} /\ saved[r] \in {None, shown[r]}

\* A run leaves a trace until its result is safe here, or its week is over. When the power
\* failed there, the trace is the request itself: whoever sends it again learns what happened.
NeverLost ==
  \A r \in Runs: starts[r] > 0 =>
    run[r] # "unknown" \/ saved[r] # None \/ away \/ asked[r] = "before"

\* A run that is over does not look as if it were still going on.
NoGhost ==
  \A r \in Runs: up /\ run[r] = "begun" => r \in inside \/ \E w \in Workers: work[w].run = r

\* Whoever waits gets an answer, and a guest made with --once goes, whoever waits or not.
Answered == \A r \in Runs: starts[r] > 0 ~> shown[r] # None \/ away
Goes == Once => \A r \in Runs: starts[r] > 0 ~> [](place = "none" /\ run[r] = "unknown")

\* Runs, and workers, are interchangeable, so one of the states that differ only in that is enough.
Same == Permutations(Runs) \cup Permutations(Workers)

\* Must break: it says that the interesting case never comes up.
NeverSeen == ~\E v, w \in Workers:
  v # w /\ work[v].run # None /\ work[v].run = work[w].run /\ starts[work[v].run] = 1
=================================================================================
