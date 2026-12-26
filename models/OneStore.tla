-------------------------------- MODULE OneStore --------------------------------
(* The way that was not taken: the packages of a guest go into the machine's   *)
(* own store, and the removal takes them out again. Every rule can be switched *)
(* off to see what it is good for.                                             *)
EXTENDS FiniteSets

CONSTANTS
  Guests, Packages,
  NameAll,       \* a guest's links name every package it uses, not only the missing ones
  NameFirst,     \* they are written before Nix starts, not when it is done
  MoveAside,     \* the removal moves them aside in one step, instead of deleting them
  TakePartial,   \* the removal also takes packages of which only a part was written
  CleanAtStart   \* what a power cut interrupted is removed at the next start

VARIABLES
  store,     \* complete packages
  partial,   \* packages of which only some files were written
  system,    \* packages that the machine's own system uses
  links,     \* per guest: links that name packages, and protect them from every cleanup
  aside,     \* per guest: links that were moved aside. They still name, and protect nothing
  needs,     \* per guest: the packages it needs
  step,      \* per guest: what is happening to it
  todo,      \* per guest: what a running removal has yet to look at. A power cut wipes it
  foreign    \* packages that are here only because of a guest. Only the claims read this

vars == <<store, partial, system, links, aside, needs, step, todo, foreign>>
nothing == [t \in Guests |-> {}]

Init ==
  /\ system \in SUBSET Packages /\ store = system
  /\ partial = {} /\ foreign = {}
  /\ links = nothing /\ aside = nothing /\ needs = nothing /\ todo = nothing
  /\ step = [t \in Guests |-> "none"]

\* Nix's own promise: it never deletes any of these.
Protected(p) ==
  \/ p \in system
  \/ \E t \in Guests: p \in links[t] \/ (step[t] = "fetching" /\ p \in needs[t])

----------------------------------------------------------------------------
Plan(t) ==
  /\ step[t] = "none"
  /\ \E S \in (SUBSET Packages) \ {{}}:
       /\ needs' = [needs EXCEPT ![t] = S]
       /\ links' = IF NameFirst
                   THEN [links EXCEPT ![t] = IF NameAll THEN S ELSE S \ store]
                   ELSE links
  /\ step' = [step EXCEPT ![t] = "fetching"]
  /\ UNCHANGED <<store, partial, system, aside, todo, foreign>>

BeginPackage(t, p) ==
  /\ step[t] = "fetching" /\ p \in needs[t] \ (store \cup partial)
  /\ partial' = partial \cup {p} /\ foreign' = foreign \cup {p}
  /\ UNCHANGED <<store, system, links, aside, needs, step, todo>>

FinishPackage(t, p) ==
  /\ step[t] = "fetching" /\ p \in needs[t] \cap partial
  /\ partial' = partial \ {p} /\ store' = store \cup {p}
  /\ UNCHANGED <<system, links, aside, needs, step, todo, foreign>>

Ready(t) ==
  /\ step[t] = "fetching" /\ needs[t] \subseteq store
  /\ step' = [step EXCEPT ![t] = "ready"]
  /\ links' = IF NameFirst THEN links ELSE [links EXCEPT ![t] = needs[t]]
  /\ UNCHANGED <<store, partial, system, aside, needs, todo, foreign>>

BeginRemoval(t) ==
  /\ step[t] = "ready" \/ (CleanAtStart /\ step[t] = "cut")
  /\ step' = [step EXCEPT ![t] = "leaving"]
  /\ todo' = [todo EXCEPT ![t] = links[t] \cup aside[t]]
  /\ aside' = IF MoveAside THEN [aside EXCEPT ![t] = @ \cup links[t]] ELSE aside
  /\ links' = [links EXCEPT ![t] = {}]
  /\ UNCHANGED <<store, partial, system, needs, foreign>>

TakePackage(t, p) ==
  /\ step[t] = "leaving" /\ p \in todo[t]
  /\ todo' = [todo EXCEPT ![t] = @ \ {p}]
  /\ store' = IF Protected(p) THEN store ELSE store \ {p}
  /\ partial' = IF Protected(p) \/ ~TakePartial THEN partial ELSE partial \ {p}
  /\ foreign' = foreign \cap (store' \cup partial')
  /\ UNCHANGED <<system, links, aside, needs, step>>

EndRemoval(t) ==
  /\ (step[t] = "leaving" /\ todo[t] = {}) \/ (~CleanAtStart /\ step[t] = "cut")
  /\ step' = [step EXCEPT ![t] = "none"]
  /\ aside' = [aside EXCEPT ![t] = {}] /\ needs' = [needs EXCEPT ![t] = {}]
  /\ links' = [links EXCEPT ![t] = {}] /\ todo' = [todo EXCEPT ![t] = {}]
  /\ UNCHANGED <<store, partial, system, foreign>>

----------------------------------------------------------------------------
\* The machine lives on by itself: other systems, the weekly cleanup, a power cut.
SwitchSystem ==
  \E S \in SUBSET Packages:
    /\ system' = S /\ store' = store \cup S
    /\ partial' = partial \ S /\ foreign' = foreign \ S
    /\ UNCHANGED <<links, aside, needs, step, todo>>

WeeklyCleanup ==
  /\ store' = {p \in store: Protected(p)} /\ partial' = {p \in partial: Protected(p)}
  /\ foreign' = foreign \cap (store' \cup partial')
  /\ UNCHANGED <<system, links, aside, needs, step, todo>>

PowerCut ==
  /\ step' = [t \in Guests |-> IF step[t] \in {"none", "ready"} THEN step[t] ELSE "cut"]
  /\ todo' = nothing
  /\ UNCHANGED <<store, partial, system, links, aside, needs, foreign>>

Next ==
  \/ \E t \in Guests: Plan(t) \/ Ready(t) \/ BeginRemoval(t) \/ EndRemoval(t)
  \/ \E t \in Guests, p \in Packages: BeginPackage(t, p) \/ FinishPackage(t, p) \/ TakePackage(t, p)
  \/ SwitchSystem \/ WeeklyCleanup \/ PowerCut

Spec == Init /\ [][Next]_vars

----------------------------------------------------------------------------
\* When no guest is there any more, no package is there only because of one.
NothingLeft == (\A t \in Guests: step[t] = "none") => foreign = {}

\* Neither the system nor another guest ever misses a package.
NothingTaken ==
  /\ system \subseteq store
  /\ \A t \in Guests: step[t] = "ready" => needs[t] \subseteq store

\* Must break: it says that the interesting case never comes up.
NeverSeen == ~\E t, u \in Guests:
  t # u /\ step[t] = "ready" /\ step[u] = "leaving" /\ needs[t] \cap todo[u] # {}
=================================================================================
