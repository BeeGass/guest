/-!
# No edit is lost

The protocol of `Edits.tla` for one file, with any number of edits, deletions, commands, transfers,
power cuts, removals and new guests in any order, and with a program there that has the file open
and writes into it later. Versions are numbered. `wanted` holds those that nobody has replaced or
deleted on purpose. `nothing_lost` says that each of them can still be found, and
`nothing_half_done` that nobody has to look for them in the middle of a transfer.

It makes no difference who changed a file, a hand or a command, or whether that is known. The list
of what came from here may reach the disk at any time, before or after the files.
-/

/-- What is on the disk of the guest about the file. -/
structure There where
  file : Option Nat
  /-- The version that came from here last. It is none when the file was deleted here. -/
  sent : Option Nat
  /-- The file that has just changed places with a new one, or was moved aside. -/
  old : Option Nat
  aside : Nat → Prop

def nothing : There := ⟨none, none, none, fun _ => False⟩

/-- Where a program writes that has opened the file. -/
inductive Pen where
  | nowhere | file | old
  | aside (v : Nat)
deriving DecidableEq

/-- An old file that a program has open is set aside with that program still writing into it. -/
def Pen.after : Pen → Option Nat → Pen
  | .old, some v => .aside v
  | .old, none => .nowhere
  | pen, _ => pen

@[grind .] theorem Pen.after_ne_old (pen : Pen) (old : Option Nat) : pen.after old ≠ .old := by
  cases pen <;> cases old <;> simp [Pen.after]

structure State where
  here : Option Nat
  now : There
  /-- The same as it would be found after a power cut. -/
  disk : There
  pen : Pen
  /-- The power failed over there, and nobody has looked at it since. -/
  cut : Prop
  next : Nat
  wanted : Nat → Prop
  /-- The version on its way there, and whether it has taken its place. -/
  move : Option (Option Nat × Bool)
  /-- The version on its way into the project here. -/
  back : Option Nat
  /-- Versions that were brought here, next to the project. -/
  box : Nat → Prop
  /-- The guest is being removed. Then nothing runs in it any more. -/
  leaving : Prop
  /-- What this removal has copied out of the guest so far. -/
  copied : Nat → Prop
  /-- What removals have kept and is safe on the machine's own disk. -/
  kept : Nat → Prop

/-- What is kept because it is not known to have come from here. -/
def There.unsent (t : There) (v : Nat) : Prop :=
  t.aside v ∨ (t.file = some v ∨ t.old = some v) ∧ t.sent ≠ some v

/-- What is wanted after the next version has replaced an old one over there. -/
def State.replaced (s : State) (old : Option Nat) (v : Nat) : Prop :=
  s.wanted v ∧ (some v ≠ old ∨ old = s.here) ∨ v = s.next

inductive Step : State → State → Prop where
  | editHere (s) :
      Step s { s with here := some s.next, next := s.next + 1
                      wanted := fun v => s.wanted v ∧ some v ≠ s.here ∨ v = s.next }
  | deleteHere (s) :
      Step s { s with here := none, wanted := fun v => s.wanted v ∧ some v ≠ s.here }
  /-- By hand or by a command. It can be written into the file or replace it. -/
  | changeThere (s) (stays : ¬ s.leaving) :
      Step s { s with now := { s.now with file := some s.next }, next := s.next + 1
                      wanted := s.replaced s.now.file }
  | deleteThere (s) (stays : ¬ s.leaving) :
      Step s { s with now := { s.now with file := none }
                      wanted := fun v =>
                        s.wanted v ∧ (some v ≠ s.now.file ∨ s.now.file = s.here) }
  | openFile (s) (stays : ¬ s.leaving) : Step s { s with pen := .file }
  | close (s) : Step s { s with pen := .nowhere }
  | writeOld (s) (h : s.pen = .old) :
      Step s { s with now := { s.now with old := some s.next }, next := s.next + 1
                      wanted := s.replaced s.now.old }
  | writeAside (s) (old : Nat) (h : s.pen = .aside old) :
      Step s { s with now := { s.now with
                        aside := fun v => s.now.aside v ∧ v ≠ old ∨ v = s.next }
                      next := s.next + 1, pen := .aside s.next, wanted := s.replaced (some old) }
  /-- A transfer reads the file here. By the time it arrives, both sides can have changed. -/
  | begin (s) (h : s.move = none) (calm : ¬ s.cut) (stays : ¬ s.leaving) :
      Step s { s with move := some (s.here, false) }
  /-- The new file changes places with the old one, or the old one is moved aside when the file was
  deleted here. Only then is it looked at. -/
  | swap (s) (new : Option Nat) (h : s.move = some (new, false)) :
      Step s { s with now := { s.now with file := new, old := s.now.file }
                      move := some (new, true), pen := if s.pen = .file then .old else s.pen }
  /-- An old one goes only if it is known to have come from here and no program has it open. -/
  | look (s) (new : Option Nat) (h : s.move = some (new, true)) :
      Step s { s with now := { s.now with
                        sent := new, old := none
                        aside := fun v => s.now.aside v ∨ s.now.old = some v ∧
                          (s.pen = .old ∨ s.now.sent ≠ some v ∧ new ≠ some v) }
                      move := none, pen := s.pen.after s.now.old }
  | catchUp (s) : Step s { s with disk := { s.now with sent := s.disk.sent } }
  | listCatchesUp (s) : Step s { s with disk := { s.disk with sent := s.now.sent } }
  /-- What was written but never reached a disk is beyond help. A removal is begun again. -/
  | powerCut (s) :
      Step s { s with now := s.disk, cut := True, move := none, pen := .nowhere
                      leaving := False, copied := fun _ => False
                      wanted := fun v => s.wanted v ∧ (s.here = some v ∨ s.disk.file = some v ∨
                        s.disk.old = some v ∨ s.disk.aside v ∨ s.box v ∨ s.kept v) }
  /-- The guest starts from the beginning, with the project as it is here. -/
  | startAfresh (s) (h : s.cut) (stays : ¬ s.leaving) :
      Step s { s with cut := False, now := { nothing with
                        aside := fun v => s.now.aside v ∨ s.now.unsent v ∧ s.here ≠ some v } }
  /-- Whatever runs there is ended. Then what is not here yet is copied out of the guest. -/
  | remove (s) :
      Step s { s with leaving := True, move := none, pen := .nowhere, copied := s.now.unsent }
  | copyIsSafe (s) : Step s { s with kept := fun v => s.kept v ∨ s.copied v }
  /-- The guest goes with its disk, and there can be a new one. -/
  | discard (s) (h : s.leaving) (safe : ∀ v, s.copied v → s.kept v) :
      Step s { s with now := nothing, disk := nothing, cut := False, leaving := False
                      copied := fun _ => False }
  | bring (s) (v : Nat) (h : s.now.aside v ∨ s.now.file = some v ∨ s.kept v) :
      Step s { s with box := fun w => s.box w ∨ w = v }
  | takeOver (s) (v : Nat) (h : s.box v) : Step s { s with back := some v }
  | putInPlace (s) (v : Nat) (h : s.back = some v) :
      Step s { s with here := some v, back := none, box := fun w => s.box w ∨ s.here = some w }

/-- What came from here has not left this side unnoticed. -/
structure FromHere (s : State) (t : There) : Prop where
  sent : ∀ v, s.wanted v → t.sent = some v → s.here = some v ∨ s.box v
  small : ∀ v, t.sent = some v ∨ t.file = some v ∨ t.old = some v ∨ t.aside v → v < s.next

structure Sound (s : State) : Prop where
  found : ∀ v, s.wanted v → s.here = some v ∨ s.now.file = some v ∨ s.now.old = some v ∨
    s.now.aside v ∨ s.box v ∨ s.kept v
  now : FromHere s s.now
  disk : FromHere s s.disk
  moving : ∀ v b, s.wanted v → s.move = some (some v, b) → s.here = some v ∨ s.box v
  tidy : ¬ s.cut → ¬ s.leaving → (∀ new, s.move ≠ some (new, true)) → s.now.old = none
  quiet : s.cut ∨ s.leaving → s.move = none
  pen : s.pen = .old → ∃ new, s.move = some (new, true)
  small : ∀ v, s.wanted v ∨ s.here = some v ∨ s.back = some v ∨ s.box v ∨ s.kept v ∨
    s.copied v → v < s.next
  moved : ∀ v b, s.move = some (some v, b) → v < s.next
  leaves : s.leaving → s.pen = .nowhere ∧
    ∀ v, s.wanted v → s.here = some v ∨ s.box v ∨ s.copied v ∨ s.kept v

theorem Step.sound {s s' : State} (h : Step s s') (g : Sound s) : Sound s' := by
  obtain ⟨g1, ⟨n1, n2⟩, ⟨d1, d2⟩, g4, g5, g6, g7, g8, g9, g10⟩ := g
  cases h <;> refine ⟨?_, ⟨?_, ?_⟩, ⟨?_, ?_⟩, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;>
    dsimp only [There.unsent, State.replaced, nothing] <;> grind

/-- A project with one file, before anything was sent anywhere. -/
def untouched : State where
  here := some 1
  now := nothing
  disk := nothing
  pen := .nowhere
  cut := False
  next := 2
  wanted := (· = 1)
  move := none
  back := none
  box := fun _ => False
  leaving := False
  copied := fun _ => False
  kept := fun _ => False

inductive Reach : State → Prop where
  | untouched : Reach untouched
  | next {s s' : State} : Reach s → Step s s' → Reach s'

theorem Reach.sound {s : State} (r : Reach s) : Sound s := by
  induction r with
  | untouched =>
    refine ⟨?_, ⟨?_, ?_⟩, ⟨?_, ?_⟩, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;>
      simp [_root_.untouched, nothing] <;> omega
  | next _ step ih => exact step.sound ih

theorem nothing_lost {s : State} (r : Reach s) (v : Nat) (h : s.wanted v) :
    s.here = some v ∨ s.now.file = some v ∨ s.now.old = some v ∨ s.now.aside v ∨ s.box v ∨
      s.kept v :=
  r.sound.found v h

theorem nothing_half_done {s : State} (r : Reach s) (calm : ¬ s.cut) (stays : ¬ s.leaving)
    (idle : s.move = none) : s.now.old = none :=
  r.sound.tidy calm stays (by simp [idle])

#print axioms nothing_lost
#print axioms nothing_half_done
