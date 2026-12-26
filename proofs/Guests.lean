/-!
# Any number of guests on one machine

The protocol of `Life.tla` on a machine that was prepared for guests, with the same steps. The model
checker went through it for two guests and one image; this is a proof for any number of both, with a
power cut possible after every step.

* `nothing_left`: whatever is there belongs to a guest that is there.
* `nothing_taken`: a guest in which something runs has all it needs, whatever happens to the others.
* `said_is_true`: what was said to be gone stays gone, also after a power cut.
-/

open Classical

/-- An image is there not at all, in part, or whole. It gets its name only when its content is
safely on the disk, so nothing else can come out of a power cut. -/
inductive Copy where
  | none | part | whole

structure Files (Guest Image : Type) where
  /-- The record of a guest. It names the image that the guest uses. -/
  record : Guest → Option Image
  folder : Guest → Prop
  /-- Protects a package of the machine's own store while the guest exists. -/
  link : Guest → Prop
  image : Image → Copy
  rubbish : Guest ⊕ Image → Prop

inductive Step (Image : Type) where
  | idle
  | naming (i : Image) (found : Prop)
  | loading
  | starting
  | ready
  | counting
  | sorting (drop : Image → Prop)
  | deleting
  | telling

structure State (Guest Image : Type) where
  now : Files Guest Image
  /-- The files as they would be found after a power cut. -/
  disk : Files Guest Image
  /-- A package of the machine's own store is there. -/
  package : Prop
  /-- The guest has brought its own copy of it. -/
  own : Guest → Prop
  step : Guest → Step Image
  lock : Option Guest
  up : Prop
  told : Guest → Prop

variable {Guest Image : Type}

noncomputable def put {α β : Type} (f : α → β) (a : α) (b : β) : α → β :=
  fun x => if x = a then b else f x

/-- What the machine does when it starts: whatever has no record goes. -/
noncomputable def Files.clean (f : Files Guest Image) : Files Guest Image where
  record := f.record
  folder t := f.folder t ∧ f.record t ≠ none
  link t := f.link t ∧ f.record t ≠ none
  image i := if f.image i = .part ∨ ∀ t, f.record t ≠ some i then .none else f.image i
  rubbish _ := False

inductive Next : State Guest Image → State Guest Image → Prop where
  | look (s) (t : Guest) (i : Image) (h : s.step t = .idle) (up : s.up) (free : s.lock = none)
      (same : s.now.record t = none ∨ s.now.record t = some i) :
      Next s { s with
        now := { s.now with folder := put s.now.folder t True, link := put s.now.link t True }
        step := put s.step t (.naming i (s.now.image i = .whole))
        lock := some t, told := put s.told t False }
  | name (s) (t : Guest) (i : Image) (found : Prop) (h : s.step t = .naming i found) :
      Next s { s with
        now := { s.now with record := put s.now.record t (some i) }
        step := put s.step t (if found then .starting else .loading)
        own := put s.own t (¬ s.package), lock := none }
  | load (s) (t : Guest) (i : Image) (h : s.step t = .loading) (uses : s.now.record t = some i)
      (missing : s.now.image i ≠ .whole) :
      Next s { s with now := { s.now with
        image := put s.now.image i (if s.now.image i = .none then .part else .whole) } }
  | start (s) (t : Guest)
      (h : s.step t = .starting ∨
        s.step t = .loading ∧ ∃ i, s.now.record t = some i ∧ s.now.image i = .whole) :
      Next s { s with step := put s.step t .ready }
  | stop (s) (t : Guest) (h : s.step t = .ready) : Next s { s with step := put s.step t .idle }
  | remove (s) (t : Guest) (h : s.step t = .idle) (up : s.up) (free : s.lock = none)
      (there : s.now.record t ≠ none) :
      Next s { s with
        now := { s.now with record := put s.now.record t none, folder := put s.now.folder t False
                            rubbish := put s.now.rubbish (.inl t) True }
        step := put s.step t .counting, lock := some t }
  | count (s) (t : Guest) (h : s.step t = .counting) :
      Next s { s with step := put s.step t (.sorting fun i => ∀ u, s.now.record u ≠ some i) }
  | sort (s) (t : Guest) (drop : Image → Prop) (h : s.step t = .sorting drop) :
      Next s { s with
        now := { s.now with
          link := put s.now.link t False
          image := fun i => if drop i then .none else s.now.image i
          rubbish := fun x => s.now.rubbish x ∨ ∃ i, x = .inr i ∧ drop i ∧ s.now.image i ≠ .none }
        step := put s.step t .deleting, lock := none }
  | delete (s) (t : Guest) (x : Guest ⊕ Image) (h : s.step t = .deleting) :
      Next s { s with now := { s.now with rubbish := put s.now.rubbish x False } }
  | flush (s) (t : Guest) (h : s.step t = .deleting) (empty : ∀ x, ¬ s.now.rubbish x) :
      Next s { s with disk := s.now, step := put s.step t .telling }
  | tell (s) (t : Guest) (h : s.step t = .telling) :
      Next s { s with step := put s.step t .idle, told := put s.told t True }
  /-- Names reach the disk in any order. Only a rename is one step: a folder is never in two places,
  and the record in it neither. -/
  | catchUp (s) (t : Guest) : Next s { s with disk := { s.disk with
        record := put s.disk.record t (s.now.record t)
        folder := put s.disk.folder t (s.now.folder t)
        rubbish := put s.disk.rubbish (.inl t) (s.now.rubbish (.inl t)) } }
  | imageCatchesUp (s) (i : Image) : Next s { s with disk := { s.disk with
        image := put s.disk.image i (s.now.image i)
        rubbish := put s.disk.rubbish (.inr i) (s.now.rubbish (.inr i)) } }
  | linkCatchesUp (s) (t : Guest) :
      Next s { s with disk := { s.disk with link := put s.disk.link t (s.now.link t) } }
  | packageComes (s) : Next s { s with package := True }
  | packageGoes (s) (unprotected : ∀ t, ¬ s.now.link t) : Next s { s with package := False }
  | powerCut (s) :
      Next s { s with now := s.disk, step := fun _ => .idle, own := fun _ => False
                      lock := none, up := False }
  | startAgain (s) (down : ¬ s.up) : Next s { s with now := s.now.clean, up := True }

/-- Only the holder of the lock is in the middle of these steps. -/
def Step.critical : Step Image → Prop
  | naming .. | counting | sorting _ => True
  | _ => False

/-- The steps of a removal, from the moment at which the folder has been moved aside. -/
def Step.leaving : Step Image → Prop
  | counting | sorting _ | deleting | telling => True
  | _ => False

def Step.running : Step Image → Prop
  | loading | starting | ready => True
  | _ => False

structure Sound (s : State Guest Image) : Prop where
  lock : ∀ t, (s.step t).critical → s.lock = some t
  leaving : ∀ t, (s.step t).leaving → s.now.record t = none ∧ ¬ s.now.folder t
  record : ∀ t, s.now.record t ≠ none → s.now.folder t
  naming : ∀ t i found, s.step t = .naming i found →
    s.now.folder t ∧ s.now.link t ∧ (found → s.now.image i = .whole) ∧
      (s.now.record t = none ∨ s.now.record t = some i)
  running : ∀ t, (s.step t).running →
    s.now.record t ≠ none ∧ s.now.link t ∧ (s.own t ∨ s.package)
  image : ∀ t i, s.step t = .starting ∨ s.step t = .ready → s.now.record t = some i →
    s.now.image i = .whole
  drop : ∀ t drop i, s.step t = .sorting drop → drop i → ∀ u, s.now.record u ≠ some i
  keep : ∀ t drop i, s.step t = .sorting drop → ¬ drop i → ∃ u, s.now.record u = some i
  images : s.up → ∀ i, s.now.image i ≠ .none →
    (∃ t, s.now.record t = some i) ∨ ∃ t, (s.step t).critical ∧ (s.step t).leaving
  folders : s.up → ∀ t, s.now.record t = none → s.now.folder t → (s.step t).critical
  links : s.up → ∀ t, s.now.record t = none → s.now.link t → (s.step t).critical
  rubbish : s.up → ∀ x, s.now.rubbish x → ∃ t, (s.step t).leaving ∧ s.step t ≠ .telling
  told : ∀ t, s.told t ∨ s.step t = .telling → s.now.record t = none ∧ s.disk.record t = none
  disk : ∀ t, s.disk.record t ≠ none → s.disk.folder t
  quiet : ∀ t, s.told t → s.step t = .idle
  down : ¬ s.up → ∀ t, s.step t = .idle

-- Eighteen steps times sixteen claims are more than the usual limit allows for one theorem.
set_option maxHeartbeats 2000000 in
theorem Next.sound {s s' : State Guest Image} (h : Next s s') (g : Sound s) : Sound s' := by
  obtain ⟨g1, g2, g3, g4, g5, g6, g7, g8, g9, g10, g11, g12, g13, g14, g15, g16⟩ := g
  cases h <;> constructor <;> (try simp only [put, Files.clean]) <;>
    first
    | assumption
    | exact fun t' d i h n => g8 t' d i (by grind) n
    | exact fun _ i h => Or.inl (g8 _ _ i (by assumption) fun d => h (by simp [d]))
    | grind [Step.critical, Step.leaving, Step.running]

/-- A machine on which nothing was ever tried. -/
def untouched (package : Prop) : State Guest Image :=
  let nothing : Files Guest Image :=
    ⟨fun _ => none, fun _ => False, fun _ => False, fun _ => .none, fun _ => False⟩
  ⟨nothing, nothing, package, fun _ => False, fun _ => .idle, none, True, fun _ => False⟩

/-- What can come of it, in any order and with a power cut anywhere. -/
inductive Reach : State Guest Image → Prop where
  | untouched (package : Prop) : Reach (untouched package)
  | next {s s' : State Guest Image} : Reach s → Next s s' → Reach s'

theorem Reach.sound {s : State Guest Image} (r : Reach s) : Sound s := by
  induction r with
  | untouched package =>
    constructor <;> simp [_root_.untouched, Step.critical, Step.leaving, Step.running]
  | next _ h ih => exact h.sound ih

theorem nothing_left {s : State Guest Image} (r : Reach s) (up : s.up)
    (still : ∀ t, s.step t = .idle ∨ s.step t = .ready) :
    (∀ x, ¬ s.now.rubbish x) ∧
      (∀ t, s.now.record t = none → ¬ s.now.folder t ∧ ¬ s.now.link t) ∧
      ∀ i, s.now.image i ≠ .none → ∃ t, s.now.record t = some i := by
  have g := r.sound
  have calm : ∀ t, ¬ (s.step t).critical ∧ ¬ (s.step t).leaving := fun t => by
    rcases still t with h | h <;> simp [h, Step.critical, Step.leaving]
  refine ⟨fun x h => ?_, fun t h => ⟨fun f => ?_, fun l => ?_⟩, fun i h => ?_⟩
  · obtain ⟨t, ht, _⟩ := g.rubbish up x h
    exact (calm t).2 ht
  · exact (calm t).1 (g.folders up t h f)
  · exact (calm t).1 (g.links up t h l)
  · exact (g.images up i h).resolve_right fun ⟨t, ht, _⟩ => (calm t).1 ht

theorem nothing_taken {s : State Guest Image} (r : Reach s) {t : Guest} (runs : s.step t = .ready) :
    (∃ i, s.now.record t = some i ∧ s.now.image i = .whole) ∧ s.now.folder t ∧
      (s.own t ∨ s.package) := by
  have g := r.sound
  have ⟨there, _, has⟩ := g.running t (by simp [runs, Step.running])
  obtain ⟨i, hi⟩ := Option.ne_none_iff_exists'.mp there
  exact ⟨⟨i, hi, g.image t i (.inr runs) hi⟩, g.record t there, has⟩

theorem said_is_true {s : State Guest Image} (r : Reach s) {t : Guest} (h : s.told t) :
    s.now.record t = none ∧ s.disk.record t = none :=
  r.sound.told t (.inl h)

/-- The claims are not empty: a guest can get to the point where something runs in it. -/
theorem can_run (t : Guest) (i : Image) : ∃ s : State Guest Image, Reach s ∧ s.step t = .ready := by
  have r0 := Reach.untouched (Guest := Guest) (Image := Image) True
  have r1 := r0.next (.look _ t i rfl trivial rfl (.inl rfl))
  have r2 := r1.next (.name _ t i _ (by simp [put]; rfl))
  have r3 := r2.next (.load _ t i (by simp [put, untouched]) (by simp [put]) (by simp [untouched]))
  have r4 := r3.next
    (.load _ t i (by simp [put, untouched]) (by simp [put]) (by simp [put, untouched]))
  have r5 := r4.next
    (.start _ t (.inr ⟨by simp [put, untouched], i, by simp [put], by simp [put, untouched]⟩))
  exact ⟨_, r5, by simp [put]⟩

#print axioms nothing_left
#print axioms nothing_taken
#print axioms said_is_true
#print axioms can_run
