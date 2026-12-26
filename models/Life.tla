---------------------------------- MODULE Life ----------------------------------
(* How guests come and go on one machine. Each has a folder with its record    *)
(* and its disk in it, and a link that protects a package of the machine's own *)
(* store. Guests share downloaded images, each of which is one file. The power *)
(* can fail at any moment, and then the machine's disk lacks whatever was      *)
(* written since the last flush.                                               *)
EXTENDS FiniteSets, TLC

CONSTANTS
  Guests, Images, None,
  Prepared,      \* the program that cleans up is part of the machine's own system
  LinkFirst,     \* protect a package of the machine first, then look whether it is there
  OneAtATime,    \* looking and naming, and moving aside, never happen at the same time
  FlushImage,    \* an image gets its name only when its content is on the disk
  MoveFirst,     \* a removal first moves the folder to the rubbish, in one step
  FlushLast,     \* a removal says that nothing is left only when the disk knows it
  CleanAtStart,  \* the machine throws rubbish away when it starts, before anything else
  CleanerFirst,  \* where that program has to be brought, it is on the disk before anything else
  CleanerLast    \* and it goes only when everything else is gone from the disk

VARIABLES
  now,           \* the files as every program sees them
  disk,          \* the files as they would be found after a power cut
  package, used, \* one package of the machine's store: is it there, does the system use it
  own,           \* per guest: it brought its own copy of that package
  step,          \* per guest: what is happening to it
  sees,          \* per guest: what it found when it looked
  lock, up,
  told           \* per guest: somebody was told that nothing is left of it

vars == <<now, disk, package, used, own, step, sees, lock, up, told>>
machine == <<package, used, up>>

(* An image is "new" when it has its name but its content is not on the disk   *)
(* yet. A power cut makes it "hollow": the names of files, with nothing in     *)
(* them. No program can tell "new", "whole" and "hollow" apart.                *)
LooksWhole(i) == now.image[i] \in {"new", "whole", "hollow"}
Unnamed(i) == \A t \in Guests: now.record[t] # i
Nothing(files) ==
  /\ files.rubbish = {} /\ \A i \in Images: files.image[i] = "none"
  /\ \A t \in Guests: files.record[t] = None /\ files.folder[t] = "none" /\ ~files.link[t]

Init ==
  /\ now = [record |-> [t \in Guests |-> None], folder |-> [t \in Guests |-> "none"],
            link |-> [t \in Guests |-> FALSE], image |-> [i \in Images |-> "none"],
            rubbish |-> {}, cleaner |-> Prepared]
  /\ disk = now /\ package = TRUE /\ used = TRUE
  /\ own = [t \in Guests |-> FALSE] /\ step = [t \in Guests |-> "idle"]
  /\ sees = [t \in Guests |-> {}] /\ lock = None /\ up = TRUE
  /\ told = [t \in Guests |-> FALSE]

Go(t, s) == step' = [step EXCEPT ![t] = s]
Take(t) == up /\ (OneAtATime => lock = None) /\ lock' = IF OneAtATime THEN t ELSE None
Give == lock' = None

----------------------------------------------------------------------------
\* A guest is made, or used again: the same steps.
Look(t) ==
  /\ step[t] = "idle" /\ Take(t) /\ Go(t, "naming")
  /\ \E i \in Images:
       /\ now.record[t] \in {None, i}
       /\ now' = [now EXCEPT !.cleaner = TRUE,
                             !.folder[t] = IF @ = "none" THEN "whole" ELSE @,
                             !.link[t] = LinkFirst \/ @]
       /\ sees' = [sees EXCEPT ![t] = {i, IF package THEN "package" ELSE "no package",
                                       IF LooksWhole(i) THEN "image" ELSE "no image"}]
  /\ disk' = IF CleanerFirst THEN [disk EXCEPT !.cleaner = TRUE] ELSE disk
  /\ told' = [told EXCEPT ![t] = FALSE]
  /\ UNCHANGED <<own, machine>>

Name(t) ==
  /\ step[t] = "naming" /\ Give
  /\ Go(t, IF "image" \in sees[t] THEN "starting" ELSE "loading")
  /\ now' = [now EXCEPT !.record[t] = CHOOSE i \in Images: i \in sees[t], !.link[t] = TRUE]
  /\ own' = [own EXCEPT ![t] = IF LinkFirst THEN ~package ELSE "no package" \in sees[t]]
  /\ sees' = [sees EXCEPT ![t] = {}]
  /\ UNCHANGED <<disk, machine, told>>

\* One guest at a time writes an image. The others that need it wait.
LoadImage(t) ==
  LET i == now.record[t] IN
  /\ step[t] = "loading" /\ ~LooksWhole(i)
  /\ now' = [now EXCEPT !.image[i] = IF @ = "none" THEN "part"
                                     ELSE IF FlushImage THEN "whole" ELSE "new"]
  /\ UNCHANGED <<disk, own, step, sees, lock, machine, told>>

Ready(t) ==
  /\ step[t] = "starting" \/ (step[t] = "loading" /\ LooksWhole(now.record[t]))
  /\ Go(t, "ready")
  /\ UNCHANGED <<now, disk, own, sees, lock, machine, told>>

Stop(t) ==      \* Nothing runs in it any more. The guest stays.
  /\ step[t] = "ready" /\ Go(t, "idle")
  /\ UNCHANGED <<now, disk, own, sees, lock, machine, told>>

----------------------------------------------------------------------------
\* The lock is held for a few renames, and not while anything is deleted.
Remove(t) ==
  /\ step[t] = "idle" /\ now.record[t] # None /\ Take(t) /\ Go(t, "counting")
  /\ now' = IF MoveFirst
            THEN [now EXCEPT !.record[t] = None, !.folder[t] = "none", !.rubbish = @ \cup {t}]
            ELSE [now EXCEPT !.folder[t] = "half"]
  /\ own' = [own EXCEPT ![t] = FALSE]
  /\ UNCHANGED <<disk, sees, machine, told>>

Count(t) ==
  /\ step[t] = "counting" /\ Go(t, "sorting")
  /\ now' = IF MoveFirst THEN now ELSE [now EXCEPT !.record[t] = None, !.folder[t] = "none"]
  /\ sees' = [sees EXCEPT ![t] = {i \in Images: \A u \in Guests \ {t}: now.record[u] # i}]
  /\ UNCHANGED <<disk, own, lock, machine, told>>

Sort(t) ==
  /\ step[t] = "sorting" /\ Go(t, "deleting") /\ Give
  /\ now' = [now EXCEPT !.link[t] = FALSE,
                        !.rubbish = @ \cup {i \in sees[t]: now.image[i] # "none"},
                        !.image = [i \in Images |-> IF i \in sees[t] THEN "none" ELSE @[i]],
                        !.cleaner = @ /\ \/ Prepared \/ CleanerLast
                                         \/ \E u \in Guests: now.record[u] # None]
  /\ sees' = [sees EXCEPT ![t] = {}]
  /\ UNCHANGED <<disk, own, machine, told>>

Delete(t) ==
  /\ step[t] = "deleting"
  /\ \E x \in now.rubbish: now' = [now EXCEPT !.rubbish = @ \ {x}]
  /\ UNCHANGED <<disk, own, step, sees, lock, machine, told>>

Flush(t) ==
  /\ step[t] = "deleting" /\ now.rubbish = {} /\ Go(t, "telling")
  /\ disk' = IF FlushLast THEN now ELSE disk
  /\ UNCHANGED <<now, own, sees, lock, machine, told>>

(* The last guest takes the program with it that would have cleaned up after   *)
(* it. It looks again and flushes first: another removal may just have ended.  *)
Tell(t) ==
  /\ step[t] = "telling" /\ (OneAtATime => lock = None) /\ Go(t, "idle")
  /\ LET last == ~Prepared /\ Nothing(now) IN
     /\ now' = [now EXCEPT !.cleaner = @ /\ ~last]
     /\ disk' = IF last THEN [now EXCEPT !.cleaner = disk.cleaner] ELSE disk
  /\ told' = [told EXCEPT ![t] = TRUE]
  /\ UNCHANGED <<own, sees, lock, machine>>

----------------------------------------------------------------------------
(* The machine: names reach the disk in any order, the system changes, the     *)
(* weekly cleanup runs, the power fails, the machine starts. Only a rename is  *)
(* one step: a folder and the record in it are never in two places.            *)
CatchUp ==
  /\ \/ \E t \in Guests: disk' = [disk EXCEPT
          !.record[t] = now.record[t], !.folder[t] = now.folder[t],
          !.rubbish = (@ \ {t}) \cup (now.rubbish \cap {t})]
     \/ \E i \in Images: disk' = [disk EXCEPT
          !.image[i] = now.image[i], !.rubbish = (@ \ {i}) \cup (now.rubbish \cap {i})]
     \/ \E t \in Guests: disk' = [disk EXCEPT !.link[t] = now.link[t]]
     \/ disk' = [disk EXCEPT !.cleaner = now.cleaner]
  /\ disk' # disk
  /\ UNCHANGED <<now, own, step, sees, lock, machine, told>>

ContentCatchesUp(i) ==
  /\ now.image[i] = "new" /\ now' = [now EXCEPT !.image[i] = "whole"]
  /\ disk' = [disk EXCEPT !.image[i] = IF @ = "new" THEN "whole" ELSE @]
  /\ UNCHANGED <<own, step, sees, lock, machine, told>>

SwitchSystem ==
  /\ used' = ~used /\ package' = (package \/ ~used)
  /\ UNCHANGED <<now, disk, own, step, sees, lock, up, told>>

WeeklyCleanup ==
  /\ package /\ ~used /\ (\A t \in Guests: ~now.link[t]) /\ package' = FALSE
  /\ UNCHANGED <<now, disk, own, step, sees, lock, used, up, told>>

PowerCut ==
  /\ now' = [disk EXCEPT !.image = [i \in Images |-> IF @[i] = "new" THEN "hollow" ELSE @[i]]]
  /\ disk' = now' /\ up' = FALSE /\ lock' = None
  /\ step' = [t \in Guests |-> "idle"] /\ sees' = [t \in Guests |-> {}]
  /\ own' = [t \in Guests |-> FALSE]
  /\ UNCHANGED <<package, used, told>>

Start ==
  LET clean == [now EXCEPT
        !.rubbish = {},
        !.folder = [t \in Guests |-> IF now.record[t] = None THEN "none" ELSE @[t]],
        !.link = [t \in Guests |-> @[t] /\ now.record[t] # None],
        !.image = [i \in Images |-> IF Unnamed(i) \/ @[i] = "part" THEN "none" ELSE @[i]]]
      last == ~Prepared /\ Nothing(clean) IN
  /\ ~up /\ up' = TRUE
  /\ IF CleanAtStart /\ now.cleaner
     THEN /\ now' = [clean EXCEPT !.cleaner = ~last]
          /\ disk' = IF last THEN clean ELSE disk
     ELSE UNCHANGED <<now, disk>>
  /\ UNCHANGED <<package, used, own, step, sees, lock, told>>

Next ==
  \/ \E t \in Guests:
       \/ Look(t) \/ Name(t) \/ LoadImage(t) \/ Ready(t) \/ Stop(t)
       \/ Remove(t) \/ Count(t) \/ Sort(t) \/ Delete(t) \/ Flush(t) \/ Tell(t)
  \/ \E i \in Images: ContentCatchesUp(i)
  \/ CatchUp \/ SwitchSystem \/ WeeklyCleanup \/ PowerCut \/ Start

Spec == Init /\ [][Next]_vars

----------------------------------------------------------------------------
Quiet == up /\ \A t \in Guests: step[t] \in {"idle", "ready"}

\* Whatever is there belongs to a guest that is there.
NothingLeft ==
  Quiet => /\ now.rubbish = {}
           /\ \A t \in Guests: now.record[t] = None => now.folder[t] = "none" /\ ~now.link[t]
           /\ \A i \in Images: now.image[i] # "none" => ~Unnamed(i)
           /\ Nothing(now) => now.cleaner = Prepared

\* A guest in which something runs has everything it needs, whatever the others do.
NothingTaken ==
  \A t \in Guests: step[t] = "ready" =>
    /\ now.record[t] \in Images /\ now.image[now.record[t]] \in {"new", "whole"}
    /\ now.folder[t] = "whole" /\ (own[t] \/ package)

\* What was said to be gone stays gone, also after a power cut.
SaidIsTrue == \A t \in Guests: told[t] => now.record[t] = None

\* Guests are interchangeable, so one of the states that differ only in that is enough.
Same == Permutations(Guests)

\* Must break: it says that the interesting case never comes up.
NeverSeen == ~(\E t, u \in Guests: told[t] /\ step[u] = "ready" /\ now.rubbish = {} /\ ~used)
=================================================================================
