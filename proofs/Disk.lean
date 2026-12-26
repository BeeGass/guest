/-!
# Guests cannot fill the machine's disk

Each guest has a disk of its own: a file on the machine's disk that grows with what is in it, up to
a size that the kernel holds it to. Before a run begins, every guest in which something runs is
counted as if its disk were full. `stays_below`: then guests never take the machine's disk beyond
the limit, for any number of them, whatever they write and however fast. Only the machine itself
can. `without_promise`: counting what the others have written so far is not enough.
-/

/-- What its disk holds, how much it can hold at most, and whether something runs in it. -/
structure Guest where
  holds : Nat
  size : Nat
  runs : Bool

/-- `own` is what the machine itself has on its disk, and `before` what it had when the last run
began. -/
structure State where
  own : Nat
  before : Nat
  guests : List Guest

/-- What a guest is counted for. With the rule it is all that its disk can hold, while it runs. -/
def Guest.counts (rule : Bool) (t : Guest) : Nat := if t.runs && rule then t.size else t.holds

def total (f : Guest → Nat) (guests : List Guest) : Nat := (guests.map f).sum

/-- A step changes the machine itself, or one guest, whichever it is. -/
inductive Step (rule : Bool) (limit : Nat) : State → State → Prop where
  | machine (s own) : Step rule limit s { s with own }
  | made (s size) : Step rule limit s { s with guests := ⟨0, size, false⟩ :: s.guests }
  | begins (own before l t r) (room : own + total (·.counts rule) (l ++ r) + t.size ≤ limit) :
      Step rule limit ⟨own, before, l ++ t :: r⟩ ⟨own, own, l ++ { t with runs := true } :: r⟩
  /-- Also at once, for example when a program reserves the space. The kernel allows no more. -/
  | writes (own before l t r holds) (runs : t.runs) (fits : holds ≤ t.size) :
      Step rule limit ⟨own, before, l ++ t :: r⟩ ⟨own, before, l ++ { t with holds } :: r⟩
  | ends (own before l t r) :
      Step rule limit ⟨own, before, l ++ t :: r⟩ ⟨own, before, l ++ { t with runs := false } :: r⟩
  | resized (own before l t r size) (idle : ¬ t.runs) (fits : t.holds ≤ size) :
      Step rule limit ⟨own, before, l ++ t :: r⟩ ⟨own, before, l ++ { t with size } :: r⟩
  | removed (own before l t r) :
      Step rule limit ⟨own, before, l ++ t :: r⟩ ⟨own, before, l ++ r⟩

inductive Reach (rule : Bool) (limit : Nat) : State → Prop where
  | nothing (own) : Reach rule limit ⟨own, 0, []⟩
  | next {s s' : State} : Reach rule limit s → Step rule limit s s' → Reach rule limit s'

@[simp] theorem total_append (f : Guest → Nat) (l r : List Guest) :
    total f (l ++ r) = total f l + total f r := by simp [total]

@[simp] theorem total_cons (f : Guest → Nat) (t : Guest) (r : List Guest) :
    total f (t :: r) = f t + total f r := by simp [total]

/-- What was promised fits, and no guest holds more than its size. -/
def Sound (limit : Nat) (s : State) : Prop :=
  s.before + total (·.counts true) s.guests ≤ limit ∧ ∀ t ∈ s.guests, t.holds ≤ t.size

theorem Step.sound {limit : Nat} {s s' : State} (h : Step true limit s s') (g : Sound limit s) :
    Sound limit s' := by
  obtain ⟨promised, fit⟩ := g
  cases h <;> refine ⟨?_, ?_⟩ <;> simp_all [Guest.counts] <;> grind

theorem Reach.sound {limit : Nat} {s : State} (r : Reach true limit s) : Sound limit s := by
  induction r with
  | nothing => simp [Sound, total]
  | next _ step ih => exact step.sound ih

theorem holds_le_counts (guests : List Guest) (fit : ∀ t ∈ guests, t.holds ≤ t.size) :
    total (·.holds) guests ≤ total (·.counts true) guests := by
  induction guests with
  | nil => simp [total]
  | cons t r ih =>
    have rest := ih fun u hu => fit u (by simp [hu])
    have one : t.holds ≤ t.counts true := by
      have := fit t (by simp)
      unfold Guest.counts; split <;> omega
    simp only [total_cons]; omega

/-- The disk is never fuller than the limit, but for what the machine itself has written since the
last run began. -/
theorem stays_below {limit : Nat} {s : State} (r : Reach true limit s) :
    s.own + total (·.holds) s.guests ≤ limit + (s.own - s.before) := by
  obtain ⟨promised, fit⟩ := r.sound
  have := holds_le_counts s.guests fit
  omega

/-- Without the rule, any number of runs can begin while their disks are still empty, and then all
of them write. -/
theorem without_promise (limit size : Nat) (some : 0 < size) (fits : size ≤ limit) (bound : Nat) :
    ∃ s, Reach false limit s ∧ s.own = 0 ∧ bound ≤ total (·.holds) s.guests := by
  have sum (f : Guest → Nat) (t : Guest) (n : Nat) : total f (List.replicate n t) = n * f t := by
    simp [total]
  have begun (n : Nat) : Reach false limit ⟨0, 0, List.replicate n ⟨0, size, true⟩⟩ := by
    induction n with
    | zero => exact .nothing 0
    | succ n ih =>
      exact (ih.next (.made _ size)).next
        (.begins 0 0 [] _ _ (by simpa [sum, Guest.counts] using fits))
  have written (m n : Nat) : Reach false limit
      ⟨0, 0, List.replicate m ⟨size, size, true⟩ ++ List.replicate n ⟨0, size, true⟩⟩ := by
    induction m generalizing n with
    | zero => simpa using begun n
    | succ m ih =>
      have := (ih (n + 1)).next (.writes 0 0 _ _ _ size rfl (Nat.le_refl _))
      simpa [List.replicate_succ'] using this
  refine ⟨_, written bound 0, rfl, ?_⟩
  simpa [sum] using Nat.le_mul_of_pos_right bound some

/-- A machine that needs no more than half of its disk for itself has room for three guests at the
same time, of a tenth of the disk each. -/
theorem three_at_once (disk own size : Nat) (half : own * 2 ≤ disk) (tenth : size * 10 ≤ disk) :
    (own + 3 * size) * 100 ≤ disk * 80 := by omega

#print axioms stays_below
#print axioms without_promise
#print axioms three_at_once
