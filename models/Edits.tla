--------------------------------- MODULE Edits ----------------------------------
(* One file of a project. It can be edited or deleted here, and changed over   *)
(* there, by hand or by a command, at any moment, also in the middle of a      *)
(* transfer. A program there can have opened the file and write into it later. *)
(* The guest has a disk of its own, which goes with it. When the power fails   *)
(* over there, every disk goes back to an earlier state. Every change makes a  *)
(* new version.                                                                *)
EXTENDS TLC

CONSTANTS
  Versions, None, \* those that are looked at, and no file
  SwapThenLook,   \* the new file changes places with the old one, and then the old one is looked at
  DeleteAside,    \* a file that was deleted here is moved aside there, and then it is looked at
  SetAside,       \* an old one that did not come from here is set aside, not deleted
  OpenCounts,     \* so is one that a program still has open, whatever is in it
  KeepAfterCut,   \* so is everything a power cut left there, also in the middle of a transfer
  EndFirst,       \* a removal ends whatever runs in the guest, and only then looks at the files
  KeepEdits,      \* it copies what is not here yet onto the machine's own disk
  KeepFirst,      \* and that is safe there before the guest and its disk go
  SameHere        \* a file that is taken over into the project is treated the same way here

VARIABLES
  here,           \* here: the version in the project
  now,            \* there: the file, the version that came from here last, the old file that
                  \* just changed places, and versions that were set aside
  pen,            \* there: where a program writes that has opened the file
  disk,           \* there: the same as now, as it would be found after a power cut
  cut,            \* there: the power failed, and nobody has looked at it since
  gone,           \* the guest is there, or being removed ("half"), or it has gone
  kept, safe,     \* there: versions that the removal has kept, and whether they are on the disk
  box,            \* here: versions that were brought back, next to the project
  used,           \* the versions that there have been
  wanted,         \* versions that nobody has replaced or deleted on purpose
  move            \* the version on its way there, and the one it was compared with if that counts

vars == <<here, now, pen, disk, cut, gone, kept, safe, box, used, wanted, move>>
Empty == [file |-> None, sent |-> None, old |-> None, aside |-> {}]
Nothing == [step |-> "none", new |-> None, old |-> None]
New == Versions \ used
Careful(new) == SwapThenLook /\ (new # None \/ DeleteAside)
Found(there) == {here, there.file, there.old} \cup there.aside \cup box
Replaced(old) == IF old = here THEN wanted ELSE wanted \ {old}

Init ==
  /\ here \in Versions /\ used = {here} /\ wanted = {here} /\ box = {} /\ move = Nothing
  /\ now = Empty /\ disk = Empty /\ pen = "nowhere" /\ cut = FALSE
  /\ gone = "no" /\ kept = {} /\ safe = FALSE

----------------------------------------------------------------------------
EditHere ==
  /\ \E v \in New: here' = v /\ used' = used \cup {v} /\ wanted' = (wanted \ {here}) \cup {v}
  /\ UNCHANGED <<now, pen, disk, cut, gone, kept, safe, box, move>>

DeleteHere ==
  /\ here # None /\ here' = None /\ wanted' = wanted \ {here}
  /\ UNCHANGED <<now, pen, disk, cut, gone, kept, safe, box, used, move>>

Runs == ~cut /\ (gone = "no" \/ (gone = "half" /\ ~EndFirst))

EditThere ==
  /\ Runs /\ now.file # None
  /\ \E v \in New: /\ now' = [now EXCEPT !.file = v] /\ used' = used \cup {v}
                   /\ wanted' = Replaced(now.file) \cup {v}
  /\ UNCHANGED <<here, pen, disk, cut, gone, kept, safe, box, move>>

Open ==
  /\ Runs /\ now.file # None /\ pen = "nowhere" /\ pen' = "file"
  /\ UNCHANGED <<here, now, disk, cut, gone, kept, safe, box, used, wanted, move>>

\* Into the file itself, that is an edit like any other. Into one that was set aside, it is found.
\* Whether a program closes the file without writing makes no difference.
WriteLater ==
  /\ pen \in {"old", "deleted"}
  /\ \E v \in New: /\ used' = used \cup {v}
                   /\ now' = IF pen = "old" THEN [now EXCEPT !.old = v] ELSE now
                   /\ wanted' = (IF pen = "old" THEN Replaced(now.old) ELSE wanted) \cup {v}
  /\ UNCHANGED <<here, pen, disk, cut, gone, kept, safe, box, move>>

----------------------------------------------------------------------------
\* From here to there. A file that never came from here is not deleted.
Begin ==
  /\ move = Nothing /\ gone = "no" /\ ~cut
  /\ here # now.file /\ (here = None => now.sent # None)
  /\ move' = [step |-> "read", new |-> here, old |-> IF Careful(here) THEN None ELSE now.file]
  /\ UNCHANGED <<here, now, pen, disk, cut, gone, kept, safe, box, used, wanted>>

Swap ==
  LET careful == Careful(move.new) IN
  /\ move.step = "read" /\ move' = [move EXCEPT !.step = "swapped"]
  /\ now' = [now EXCEPT !.file = move.new, !.old = IF careful THEN now.file ELSE move.old]
  /\ pen' = IF pen # "file" THEN pen ELSE IF careful THEN "old" ELSE "deleted"
  /\ UNCHANGED <<here, disk, cut, gone, kept, safe, box, used, wanted>>

LookAtOld ==
  LET open == OpenCounts /\ pen = "old"
      keep == SetAside /\ now.old # None /\ (open \/ now.old \notin {now.sent, move.new}) IN
  /\ move.step = "swapped" /\ move' = Nothing
  /\ now' = [now EXCEPT !.sent = move.new, !.old = None,
                        !.aside = IF keep THEN @ \cup {now.old} ELSE @]
  /\ pen' = IF pen # "old" THEN pen ELSE IF keep THEN "nowhere" ELSE "deleted"
  /\ UNCHANGED <<here, disk, cut, gone, kept, safe, box, used, wanted>>

----------------------------------------------------------------------------
CatchUp ==
  /\ \/ disk # now /\ disk' = now /\ UNCHANGED safe
     \/ kept # {} /\ ~safe /\ safe' = TRUE /\ UNCHANGED disk
  /\ UNCHANGED <<here, now, pen, cut, gone, kept, box, used, wanted, move>>

\* What was written but never reached the guest's disk is beyond help. The others count. A removal
\* that was cut begins again from the beginning.
PowerCut ==
  /\ now' = disk /\ pen' = "nowhere" /\ move' = Nothing /\ cut' = (gone # "yes")
  /\ gone' = (IF gone = "yes" THEN "yes" ELSE "no")
  /\ kept' = (IF gone = "yes" /\ safe THEN kept ELSE {}) /\ safe' = (kept' # {})
  /\ wanted' = IF gone = "yes" THEN wanted ELSE wanted \cap Found(disk)
  /\ UNCHANGED <<here, disk, box, used>>

\* The guest starts from the beginning, with the project as it is here.
StartAfresh ==
  /\ cut /\ gone = "no" /\ cut' = FALSE
  /\ LET keep == IF KeepAfterCut THEN {now.file, now.old} \ {None, now.sent, here} ELSE {} IN
     now' = [Empty EXCEPT !.aside = now.aside \cup keep]
  /\ UNCHANGED <<here, pen, disk, gone, kept, safe, box, used, wanted, move>>

----------------------------------------------------------------------------
Remove ==
  /\ gone = "no" /\ gone' = "half" /\ move' = Nothing
  /\ pen' = IF EndFirst THEN "nowhere" ELSE pen
  /\ kept' = IF KeepEdits THEN now.aside \cup ({now.file, now.old} \ {None, now.sent}) ELSE {}
  /\ UNCHANGED <<here, now, disk, cut, safe, box, used, wanted>>

Discard ==
  /\ gone = "half" /\ (KeepFirst => safe \/ kept = {}) /\ gone' = "yes"
  /\ now' = Empty /\ disk' = Empty /\ pen' = "nowhere" /\ cut' = FALSE
  /\ UNCHANGED <<here, kept, safe, box, used, wanted, move>>

----------------------------------------------------------------------------
\* From there to here: next to the project, and into it when the user says so.
Bring ==
  /\ \E v \in (now.aside \cup kept \cup {now.file}) \ (box \cup {None, now.sent}):
       box' = box \cup {v}
  /\ UNCHANGED <<here, now, pen, disk, cut, gone, kept, safe, used, wanted, move>>

TakeOver ==
  /\ here' \in box \ {here}
  /\ box' = IF SameHere THEN box \cup ({here} \ {None}) ELSE box
  /\ UNCHANGED <<now, pen, disk, cut, gone, kept, safe, used, wanted, move>>

Next == \/ EditHere \/ DeleteHere \/ EditThere \/ Open \/ WriteLater
        \/ Begin \/ Swap \/ LookAtOld \/ CatchUp \/ PowerCut \/ StartAfresh
        \/ Remove \/ Discard \/ Bring \/ TakeOver

Spec == Init /\ [][Next]_vars

----------------------------------------------------------------------------
\* Every version that nobody has replaced or deleted on purpose can still be found somewhere.
NothingLost == wanted \subseteq Found(now) \cup kept

\* Versions are interchangeable, so one of the states that differ only in that is enough.
Same == Permutations(Versions)

\* Must break: it says that the interesting case never comes up.
NeverSeen == ~(cut /\ now.old \in wanted \ ({here} \cup box))
=================================================================================
