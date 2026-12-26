/-!
# Layers and accounts

Before Linux 7.3 the kernel cannot give a finished stack of layers other owners. Since 5.19 it can
do so for each layer before they are stacked. `view_map` says that this shows the same files with
the same owners. `never_shared` and `not_the_machines` say that two guests never have an account in
common, and none with the machine, although they read the same stored image. `any_numbers` says that
a guest can get other accounts at every start, because what is stored never has one of them in it.
-/

abbrev Path := List String

/-- What one layer says about a path. `gone` hides what lies below. A closed folder hides what the
layers below have in it. -/
inductive Entry (Owner Content : Type) where
  | file (owner : Owner) (content : Content)
  | folder (owner : Owner) (closed : Bool)
  | gone

/-- A layer says something about some paths, and nothing about the others. -/
abbrev Layer (Owner Content : Type) := Path → Option (Entry Owner Content)

variable {Owner Owner' Content : Type}

def Entry.map (f : Owner → Owner') : Entry Owner Content → Entry Owner' Content
  | file o c => file (f o) c
  | folder o closed => folder (f o) closed
  | gone => gone

def Layer.map (f : Owner → Owner') (l : Layer Owner Content) : Layer Owner' Content :=
  fun p => (l p).map (Entry.map f)

/-- Whether an entry at a folder above a path hides that path in the layers below. -/
def Entry.hides : Entry Owner Content → Bool
  | file .. => true
  | folder _ closed => closed
  | gone => true

/-- Whether a layer hides a path in the layers below, by any of the folders above it. -/
def Layer.hides (l : Layer Owner Content) (p : Path) : Bool :=
  (List.range p.length).any fun n => ((l (p.take n)).map Entry.hides).getD false

/-- What a stack of layers shows at a path, the uppermost layer first. -/
def view : List (Layer Owner Content) → Path → Option (Entry Owner Content)
  | [], _ => none
  | l :: below, p =>
    match l p with
    | some .gone => none
    | some e => some e
    | none => if l.hides p then none else view below p

theorem Entry.hides_map (f : Owner → Owner') (e : Entry Owner Content) :
    (e.map f).hides = e.hides := by
  cases e <;> rfl

theorem Layer.hides_map (f : Owner → Owner') (l : Layer Owner Content) (p : Path) :
    (l.map f).hides p = l.hides p := by
  unfold Layer.hides
  congr 1
  funext n
  cases h : l (p.take n) <;> simp [Layer.map, h, Entry.hides_map]

/-- Giving every layer other owners and stacking them shows what giving other owners to the
finished stack would show. -/
theorem view_map (f : Owner → Owner') (layers : List (Layer Owner Content)) (p : Path) :
    view (layers.map (Layer.map f)) p = (view layers p).map (Entry.map f) := by
  induction layers with
  | nil => rfl
  | cons l below ih =>
    cases h : l p with
    | none => by_cases hid : l.hides p <;> simp [view, Layer.map, h, ← ih, Layer.hides_map, hid] <;>
        simp [← Layer.map, Layer.hides_map, hid]
    | some e => cases e <;> simp [view, Layer.map, h, Entry.map]

/-! ## Accounts: every guest has a block of 65,536 numbers above the machine's own -/

def block : Nat := 65536

/-- The number that an account of a guest has on the machine. -/
def outside (slot account : Nat) : Nat := block * (slot + 1) + account

theorem never_shared {slot slot' a a' : Nat} (ha : a < block) (ha' : a' < block)
    (h : outside slot a = outside slot' a') : slot = slot' ∧ a = a' := by
  unfold outside block at *
  omega

theorem not_the_machines (slot a own : Nat) (h : own < block) : outside slot a ≠ own := by
  unfold outside block at *
  omega

/-- The way back: what a guest calls the account that has this number on the machine. -/
def inside (slot number : Nat) : Nat := number - block * (slot + 1)

theorem inside_outside (slot account : Nat) : inside slot (outside slot account) = account := by
  unfold inside outside
  omega

/-- Every layer is stored with the numbers that a guest knows, its own disk like the others, and
gets the accounts of the guest when it is mounted. So the guest finds the owners that are stored,
whichever block of accounts it has this time. -/
theorem any_numbers (slot : Nat) (layers : List (Layer Nat Content)) (p : Path) :
    (view (layers.map (Layer.map (outside slot))) p).map (Entry.map (inside slot)) =
      view layers p := by
  rw [view_map]
  cases view layers p with
  | none => rfl
  | some e => cases e <;> simp [Entry.map, inside_outside]

#print axioms view_map
#print axioms never_shared
#print axioms not_the_machines
#print axioms any_numbers
