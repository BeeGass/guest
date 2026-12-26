--------------------------------- MODULE Hands ----------------------------------
(* Who changed a file over there: somebody by hand in a shell, or a command?   *)
(* An edit made by hand stays until the project here changes too, and what a   *)
(* command did goes with the next transfer. A file does not say who wrote it,  *)
(* so that is worked out from two looks at the files, and from whether a shell *)
(* has used processor time in between. Several shells can be open, for hours   *)
(* and also while commands are running. Nobody stops for a look: the clocks of *)
(* the shells are read, then the files, then the clocks once more, and all the *)
(* while the others go on.                                                     *)
EXTENDS Naturals

CONSTANTS
  Max,            \* the number of versions that are looked at
  Shells, Runs,   \* the number of shells, and of commands, at the same time
  RememberSent,   \* there, it is noted which version came from here last
  OnlyWhatCame,   \* a file that never came from here is not deleted
  LookAtEnd,      \* the files are looked at when a shell ends
  LookAtStart,    \* and when one begins
  LookAtRuns,     \* and when a command begins, and when it ends
  AskTheKernel,   \* a shell that has used no processor time since the last look changed nothing
  ClockBefore,    \* that is counted from a moment before the files were read in the last look
  ClockAfter      \* and up to a moment after they have been read in this one

VARIABLES
  here, file,     \* the version here and there. 0 is no file
  sent,           \* the version that came from here last
  idle, busy,     \* the shells that have used no processor time since the last look, and the others
  runs,           \* the commands that are running
  look,           \* what the look that is going on is for, and what it has found so far
  again, also,    \* how many shells have done something since it began, and who has at all
  seen, was,      \* the version when the files were last read, and whether it was made by hand
  byHand,         \* it is believed that the file was changed by hand
  truth,          \* it was
  since,          \* who has done something since the last look began
  doubt,          \* a command changed the file while a shell did something, too
  next

shells == idle + busy
clocks == <<idle, busy, again>>
vars == <<here, file, sent, clocks, runs, look, also, seen, was, byHand, truth, since, doubt, next>>
None == [for |-> "nothing", read |-> FALSE, differs |-> FALSE, acted |-> FALSE, ended |-> FALSE]
Looking == look # None

Init ==
  /\ here = 1 /\ file = 0 /\ sent = 0 /\ idle = 0 /\ busy = 0 /\ runs = 0 /\ next = 2
  /\ look = None /\ again = 0 /\ also = {} /\ seen = 0 /\ was = FALSE
  /\ byHand = FALSE /\ truth = FALSE /\ since = {} /\ doubt = FALSE

EditHere ==
  /\ \/ next <= Max /\ here' = next /\ next' = next + 1
     \/ here # 0 /\ here' = 0 /\ UNCHANGED next
  /\ UNCHANGED <<file, sent, clocks, runs, look, also, seen, was, byHand, truth, since, doubt>>

----------------------------------------------------------------------------
\* A new version, or the file is deleted. Of a change that was undone, nothing is left.
Change(by) ==
  /\ \/ next <= Max /\ file' = next /\ next' = next + 1
     \/ file # 0 /\ file' = 0 /\ UNCHANGED next
  /\ truth' = IF file' = seen THEN was ELSE by

DoneBy(who) ==
  /\ since' = since \cup {who} /\ doubt' = (doubt \/ since' = {"shell", "command"})
  /\ also' = IF Looking THEN also \cup {who} ELSE also
  /\ UNCHANGED <<here, sent, runs, look, seen, was, byHand>>

\* One of the shells uses processor time: an idle one, one that has not done so since the look that
\* is going on began, or one that has.
Uses ==
  LET more == IF Looking THEN again + 1 ELSE 0 IN
  \/ idle > 0 /\ idle' = idle - 1 /\ busy' = busy + 1 /\ again' = more
  \/ busy > again /\ again' = more /\ UNCHANGED <<idle, busy>>
  \/ again > 0 /\ UNCHANGED clocks

EditThere == Uses /\ Change(TRUE) /\ DoneBy("shell")
OtherInput == Uses /\ DoneBy("shell") /\ UNCHANGED <<file, truth, next>>
CommandChanges == runs > 0 /\ Change(truth) /\ DoneBy("command") /\ UNCHANGED clocks

----------------------------------------------------------------------------
\* What a look is for waits until it is over. Whatever ends has ended before it begins, and the time
\* that a shell has used is asked for once more when it is over.
Look(what, ended) ==
  /\ look' = [None EXCEPT !.for = what, !.acted = (busy' > 0), !.ended = ended]
  /\ again' = 0 /\ also' = {}
  /\ UNCHANGED <<here, file, sent, seen, was, byHand, truth, since, doubt, next>>
NoLook ==
  /\ since' = {}
  /\ UNCHANGED <<here, file, sent, again, look, also, seen, was, byHand, truth, doubt, next>>

ShellBegins ==
  /\ ~Looking /\ shells < Shells /\ UNCHANGED <<busy, runs>>
  /\ IF LookAtStart THEN UNCHANGED idle /\ Look("shell", FALSE) ELSE idle' = idle + 1 /\ NoLook

ShellEnds ==
  /\ ~Looking /\ UNCHANGED runs
  /\ \/ idle > 0 /\ idle' = idle - 1 /\ UNCHANGED busy
     \/ busy > 0 /\ busy' = busy - 1 /\ UNCHANGED idle
  /\ IF LookAtEnd THEN Look("shell ended", busy' < busy) ELSE NoLook

RunBegins ==
  /\ ~Looking /\ runs < Runs /\ UNCHANGED <<idle, busy>>
  /\ IF LookAtRuns THEN UNCHANGED runs /\ Look("run", FALSE) ELSE runs' = runs + 1 /\ NoLook

RunEnds ==
  /\ ~Looking /\ runs > 0 /\ runs' = runs - 1 /\ UNCHANGED <<idle, busy>>
  /\ IF LookAtRuns THEN Look("run ended", FALSE) ELSE NoLook

\* Files wait until no command is running, but not until the shells are closed.
Transfer ==
  /\ ~Looking /\ runs = 0 /\ here # file /\ UNCHANGED <<idle, busy, runs>>
  /\ Look("transfer", FALSE)

----------------------------------------------------------------------------
ReadFiles ==
  /\ Looking /\ ~look.read /\ look' = [look EXCEPT !.read = TRUE, !.differs = (file # seen)]
  /\ seen' = file /\ was' = truth
  /\ UNCHANGED <<here, file, sent, clocks, runs, also, byHand, truth, since, doubt, next>>

Active == IF AskTheKernel THEN look.ended \/ (IF ClockAfter THEN busy > 0 ELSE look.acted)
                          ELSE look.for = "shell ended" \/ shells > 0
Changed == byHand \/ (look.differs /\ Active)
Replaces ==
  /\ look.for = "transfer" /\ here # seen
  /\ RememberSent => here # sent \/ ~Changed
  /\ OnlyWhatCame => here # 0 \/ sent # 0

EndLook ==
  LET new == IF look.for = "shell" THEN 1 ELSE 0
      still == IF ClockBefore THEN again ELSE 0 IN
  /\ look.read /\ look' = None /\ since' = also /\ also' = {}
  /\ busy' = still /\ idle' = shells + new - still /\ again' = 0
  /\ runs' = IF look.for = "run" THEN runs + 1 ELSE runs
  /\ IF Replaces
     THEN /\ file' = here /\ sent' = here /\ seen' = here
          /\ byHand' = FALSE /\ truth' = FALSE /\ was' = FALSE /\ doubt' = FALSE
     ELSE byHand' = Changed /\ UNCHANGED <<file, sent, seen, truth, was, doubt>>
  /\ UNCHANGED <<here, next>>

Next == \/ EditHere \/ EditThere \/ OtherInput \/ CommandChanges
        \/ ShellBegins \/ ShellEnds \/ RunBegins \/ RunEnds \/ Transfer
        \/ ReadFiles \/ EndLook
Spec == Init /\ [][Next]_vars

----------------------------------------------------------------------------
\* An edit made there by hand is replaced only when the project here has changed too. One that is
\* saved while the files change places is set aside then, which is the subject of Edits.tla.
EditStays == [][EndLook /\ Replaces /\ truth /\ file = seen => here # sent]_vars

\* Results, and whatever else was made there, are not deleted because they are not here.
ResultsStay == [][EndLook /\ Replaces /\ here = 0 => sent # 0]_vars

\* What a command did is taken for an edit only when a shell did something at the same time.
NoFalseAlarm == byHand /\ ~truth => doubt

\* Must break: it says that the interesting case never comes up.
NeverSeen == ~(~Looking /\ idle > 0 /\ ~byHand /\ sent # 0 /\ seen \notin {0, sent})
=================================================================================
