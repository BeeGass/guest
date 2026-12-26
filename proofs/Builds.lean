/-!
# A build never works with an old result

Any number of files, made from each other in any way, by a tool that makes a thing again when
something it is made of has a later time (`make`, and `cargo` in the same way). A project may also
contain things that are made from its other files. One of them can be out of date, but then
something that goes into it is newer here, so the tool would make it again here as well.

Between the transfers, commands there build what they like, in part or all of it, in any number of
attempts, change files and delete them. `never_stale`: when the tool finds nothing more to do for a
thing, it is what the project here gives. The rules that this needs are the hypotheses of `Transfer`
and `Reach`:

* files that arrive get times that are later than everything there (`later`),
* in the order that they have here (`order`), and what is newer here than one of them comes along
  (`newer`),
* what does not come is there already (`same`). After a transfer that was broken off, that is not
  enough, and everything comes (`first`),
* nothing is built while the clock there is behind (`clock`).

Times can be of any kind. When a project contains nothing that is made from its other files, its
times here can be taken as all the same. Then whole seconds are enough, and one for all files.
-/

variable {Content : Type}

/-- What is made from what. A thing is only made from things with a smaller number. A source is
made from nothing. `make i` says what comes out, given what the others are. -/
structure Rules (Content : Type) where
  parts : Nat → List Nat
  make : Nat → (Nat → Content) → Content
  smaller : ∀ i, ∀ j ∈ parts i, j < i
  only_parts : ∀ i c c', (∀ j ∈ parts i, c j = c' j) → make i c = make i c'

variable {r : Rules Content}

/-- What a thing should be: the sources as they are, and everything else made from them. -/
def right (r : Rules Content) (sources : Nat → Content) (i : Nat) : Content :=
  if r.parts i = [] then sources i
  else r.make i fun j => if _h : j < i then right r sources j else sources j
termination_by i

/-- What goes into a thing, directly or through others. -/
inductive Needs (r : Rules Content) : Nat → Nat → Prop where
  | part {i j : Nat} : j ∈ r.parts i → Needs r i j
  | through {i k j : Nat} : k ∈ r.parts i → Needs r k j → Needs r i j

/-- The project here at some moment. -/
structure Project (r : Rules Content) where
  has : Nat → Prop
  time : Nat → Nat
  content : Nat → Content
  sources : ∀ i, r.parts i = [] → has i
  sound : ∀ i, has i → r.parts i ≠ [] →
    content i = right r content i ∨ ∃ j, has j ∧ Needs r i j ∧ time i < time j

/-- The folder there. What is not in it has the time 0. `last` is when something last happened. -/
structure Folder (Content : Type) where
  time : Nat → Nat
  content : Nat → Content
  last : Nat

/-- Those that `comes` names arrive, each with its new time, and it is over at the time `now`. -/
structure Transfer (s : Folder Content) (p : Project r) (comes : Nat → Bool) (time : Nat → Nat)
    (now : Nat) : Prop where
  ours : ∀ i, comes i → p.has i
  newer : ∀ i j, comes i → p.has j → p.time i < p.time j → comes j
  order : ∀ i j, comes i → comes j → p.time i < p.time j → time i < time j
  later : ∀ i, comes i → s.last < time i ∧ time i ≤ now
  forward : s.last ≤ now

def Folder.after (s : Folder Content) (p : Project r) (comes : Nat → Bool) (time : Nat → Nat)
    (now : Nat) : Folder Content where
  time i := if comes i then time i else s.time i
  content i := if comes i then p.content i else s.content i
  last := now

def Folder.put (s : Folder Content) (i time : Nat) (content : Content) (now : Nat) :
    Folder Content where
  time j := if j = i then time else s.time j
  content j := if j = i then content else s.content j
  last := now

/-- It is there, and the tool finds nothing to do for it. -/
def UpToDate (r : Rules Content) (s : Folder Content) (i : Nat) : Prop :=
  s.time i ≠ 0 ∧ ∀ j ∈ r.parts i, s.time j ≤ s.time i

/-- What can become of the folder. A tool makes a thing when all that goes into it is up to date. -/
inductive Reach (r : Rules Content) : Folder Content → Prop where
  /-- All files come, into any folder: an empty one, or whatever a broken transfer has left. -/
  | first {s p comes time now} (any : ∀ i, s.time i ≤ s.last)
      (t : Transfer (r := r) s p comes time now) (all : ∀ i, p.has i → comes i) :
      Reach r (s.after p comes time now)
  | next {s p comes time now} (before : Reach r s) (t : Transfer (r := r) s p comes time now)
      (same : ∀ i, p.has i → ¬ comes i → s.content i = p.content i) :
      Reach r (s.after p comes time now)
  | build {s i now} (before : Reach r s) (made : r.parts i ≠ [])
      (ready : ∀ j, Needs r i j → UpToDate r s j) (clock : s.last ≤ now) :
      Reach r (s.put i now (r.make i s.content) now)
  /-- A command changes a source there. The next transfer brings the one from here again. -/
  | change {s i now c} (before : Reach r s) (source : r.parts i = []) (clock : s.last < now) :
      Reach r (s.put i now c now)
  | delete {s i} (before : Reach r s) : Reach r (s.put i 0 (s.content i) s.last)

theorem right_source {f : Nat → Content} {i : Nat} (source : r.parts i = []) :
    right r f i = f i := by unfold right; simp [source]

theorem right_made {f : Nat → Content} {i : Nat} (made : r.parts i ≠ []) :
    right r f i = r.make i (right r f) := by
  rw [right]; simp only [made, ite_false]
  exact r.only_parts i _ _ fun j hj => by simp [r.smaller i j hj]

/-- Only the sources that go into a thing matter for it. -/
theorem right_congr {f g : Nat → Content} (i : Nat) (own : r.parts i = [] → f i = g i)
    (same : ∀ j, Needs r i j → r.parts j = [] → f j = g j) : right r f i = right r g i := by
  induction i using Nat.strongRecOn with
  | _ i ih =>
    by_cases source : r.parts i = []
    · rw [right_source source, right_source source, own source]
    · rw [right_made source, right_made source]
      exact r.only_parts i _ _ fun j hj => ih j (r.smaller i j hj) (same j (.part hj))
        fun k hk => same k (.through hj hk)

theorem needs_source (i : Nat) (made : r.parts i ≠ []) : ∃ j, Needs r i j ∧ r.parts j = [] := by
  induction i using Nat.strongRecOn with
  | _ i ih =>
    obtain ⟨k, hk⟩ := List.exists_mem_of_ne_nil _ made
    by_cases source : r.parts k = []
    · exact ⟨k, .part hk, source⟩
    · obtain ⟨j, hj, s⟩ := ih k (r.smaller i k hk) source
      exact ⟨j, .through hk hj, s⟩

/-- What is there is right, or something that goes into it is newer, or missing since. -/
structure Good (r : Rules Content) (s : Folder Content) : Prop where
  bound : ∀ i, s.time i ≤ s.last
  fits : ∀ i, r.parts i ≠ [] → s.time i = 0 ∨ s.content i = right r s.content i ∨
    ∃ j, Needs r i j ∧ (s.time i < s.time j ∨ s.time j = 0 ∧ s.time i < s.last)

theorem Good.settled {s : Folder Content} (g : Good r s) {i : Nat} (own : UpToDate r s i)
    (ready : ∀ j, Needs r i j → UpToDate r s j) : s.content i = right r s.content i := by
  have older {i j : Nat} (n : Needs r i j) (own : UpToDate r s i)
      (ready : ∀ j, Needs r i j → UpToDate r s j) : s.time j ≤ s.time i := by
    induction n with
    | part hj => exact own.2 _ hj
    | through hk _ ih =>
      exact Nat.le_trans (ih (ready _ (.part hk)) fun j n => ready j (.through hk n)) (own.2 _ hk)
  by_cases source : r.parts i = []
  · exact (right_source source).symm
  · rcases g.fits i source with z | f | ⟨j, n, lt | ⟨z, _⟩⟩
    · exact absurd z own.1
    · exact f
    · exact absurd (older n own ready) (Nat.not_le_of_lt lt)
    · exact absurd z (ready j n).1

theorem good_after {s : Folder Content} {p : Project r} {comes time now}
    (bound : ∀ i, s.time i ≤ s.last) (t : Transfer s p comes time now)
    (arrived : ∀ i, r.parts i = [] → (s.after p comes time now).content i = p.content i)
    (rest : ∀ i, r.parts i ≠ [] → ¬ comes i → (∀ j, Needs r i j → r.parts j = [] → ¬ comes j) →
      s.time i = 0 ∨ s.content i = right r p.content i ∨
        ∃ j, Needs r i j ∧ (s.time i < s.time j ∨ s.time j = 0 ∧ s.time i < s.last)) :
    Good r (s.after p comes time now) := by
  refine ⟨fun i => ?_, fun i made => ?_⟩
  · have := bound i
    have := t.forward
    by_cases c : comes i
    · simpa [Folder.after, c] using (t.later i c).2
    · simp [Folder.after, c]; omega
  · rw [right_congr (g := p.content) i (absurd · made) fun j _ source => arrived j source]
    by_cases c : comes i
    · rcases p.sound i (t.ours i c) made with f | ⟨j, hj, n, lt⟩
      · exact .inr (.inl (by simpa [Folder.after, c] using f))
      · have cj := t.newer i j c hj lt
        exact .inr (.inr ⟨j, n, .inl (by simpa [Folder.after, c, cj] using t.order i j c cj lt)⟩)
    · by_cases some : ∃ j, Needs r i j ∧ r.parts j = [] ∧ comes j
      · obtain ⟨j, n, _, cj⟩ := some
        have := (t.later j cj).1
        have := bound i
        exact .inr (.inr ⟨j, n, .inl (by simp [Folder.after, c, cj]; omega)⟩)
      · rcases rest i made c fun j n source cj => some ⟨j, n, source, cj⟩ with z | f | ⟨j, n, h⟩
        · exact .inl (by simpa [Folder.after, c] using z)
        · exact .inr (.inl (by simpa [Folder.after, c] using f))
        · refine .inr (.inr ⟨j, n, ?_⟩)
          have := t.forward
          have := bound i
          by_cases cj : comes j
          · have := (t.later j cj).1
            exact .inl (by simp [Folder.after, c, cj]; omega)
          · simp only [Folder.after, c, cj, Bool.false_eq_true, ite_false]; omega

theorem Reach.good {s : Folder Content} (reach : Reach r s) : Good r s := by
  induction reach with
  | @first s p comes time now any t all =>
    refine good_after any t (fun i source => ?_) fun i made _ none => ?_
    · simp [Folder.after, all i (p.sources i source)]
    · obtain ⟨j, n, source⟩ := needs_source i made
      exact absurd (all j (p.sources j source)) (none j n source)
  | @next s p comes time now _ t same g =>
    refine good_after g.bound t (fun i source => ?_) fun i made _ none => ?_
    · by_cases c : comes i
      · simp [Folder.after, c]
      · simpa [Folder.after, c] using same i (p.sources i source) c
    · rw [← right_congr (f := s.content) i (absurd · made) fun j n source =>
        same j (p.sources j source) (none j n source)]
      exact g.fits i made
  | @build s i now _ made ready clock g =>
    have right_parts : ∀ j ∈ r.parts i, s.content j = right r s.content j := fun j hj =>
      g.settled (ready j (.part hj)) fun k n => ready k (.through hj n)
    refine ⟨fun j => ?_, fun k made_k => ?_⟩
    · have := g.bound j
      by_cases e : j = i <;> simp [Folder.put, e]; omega
    · rw [right_congr (g := s.content) k (absurd · made_k) fun j _ source => by
        have : j ≠ i := fun e => made (e ▸ source)
        simp [Folder.put, this]]
      by_cases e : k = i
      · subst e
        refine .inr (.inl ?_)
        rw [right_made made]
        simpa [Folder.put] using r.only_parts k _ _ right_parts
      · have := g.bound k
        rcases g.fits k made_k with z | f | ⟨j, n, h⟩
        · exact .inl (by simpa [Folder.put, e] using z)
        · exact .inr (.inl (by simpa [Folder.put, e] using f))
        · have := g.bound j
          refine .inr (.inr ⟨j, n, ?_⟩)
          by_cases e' : j = i
          · subst e'; simp [Folder.put, e]; omega
          · simp [Folder.put, e, e']; omega
  | @change s i now c _ source clock g =>
    refine ⟨fun j => ?_, fun k made => ?_⟩
    · have := g.bound j
      by_cases e : j = i <;> simp [Folder.put, e]; omega
    · have e : k ≠ i := fun e => made (e ▸ source)
      have := g.bound k
      by_cases used : Needs r k i
      · exact .inr (.inr ⟨i, used, .inl (by simp [Folder.put, e]; omega)⟩)
      · rw [right_congr (g := s.content) k (absurd · made) fun j n _ => by
          have : j ≠ i := fun e => used (e ▸ n)
          simp [Folder.put, this]]
        rcases g.fits k made with z | f | ⟨j, n, h⟩
        · exact .inl (by simpa [Folder.put, e] using z)
        · exact .inr (.inl (by simpa [Folder.put, e] using f))
        · have e' : j ≠ i := fun e => used (e ▸ n)
          exact .inr (.inr ⟨j, n, by simp [Folder.put, e, e']; omega⟩)
  | @delete s i _ g =>
    have same : (s.put i 0 (s.content i) s.last).content = s.content := by
      funext j; by_cases e : j = i <;> simp [Folder.put, e]
    refine ⟨fun j => ?_, fun k made => ?_⟩
    · by_cases e : j = i
      · simp [Folder.put, e]
      · simpa [Folder.put, e] using g.bound j
    · rw [same]
      by_cases e : k = i
      · exact .inl (by simp [Folder.put, e])
      · rcases g.fits k made with z | f | ⟨j, n, h⟩
        · exact .inl (by simpa [Folder.put, e] using z)
        · exact .inr (.inl f)
        · have := g.bound j
          refine .inr (.inr ⟨j, n, ?_⟩)
          by_cases e' : j = i
          · subst e'; simp [Folder.put, e]; omega
          · simpa [Folder.put, e, e'] using h

/-- Once the sources from here are there, and the tool has nothing more to do for a thing and for
what goes into it, the thing is what the project here gives. -/
theorem never_stale {s : Folder Content} (reach : Reach r s) {here : Nat → Content}
    (sources : ∀ i, r.parts i = [] → s.content i = here i) (i : Nat) (own : UpToDate r s i)
    (ready : ∀ j, Needs r i j → UpToDate r s j) : s.content i = right r here i := by
  rw [← right_congr (f := s.content) i (sources i) fun j _ source => sources j source]
  exact reach.good.settled own ready

/-- The claim is not empty. File 1 is made from file 0, and the project contains it out of date.
The files arrive, and 1 and then 2 are made there, all in one second. -/
theorem can_build : ∃ (r : Rules Nat) (p : Project r) (s : Folder Nat),
    Reach r s ∧ p.has 1 ∧ p.content 1 ≠ right r p.content 1 ∧ (∀ i, UpToDate r s i) ∧
    (∀ i, r.parts i = [] → s.content i = p.content i) ∧ s.content 2 = p.content 0 + 2 := by
  let r : Rules Nat :=
    { parts := fun i => if i = 1 then [0] else if i = 2 then [1] else []
      make := fun i c => if i = 1 then c 0 + 1 else if i = 2 then c 1 + 1 else 0
      smaller := by grind
      only_parts := by grind }
  have parts (i : Nat) : r.parts i = if i = 1 then [0] else if i = 2 then [1] else [] := rfl
  have zero {j : Nat} (n : Needs r 0 j) : False := by cases n <;> grind
  have one {j : Nat} (n : Needs r 1 j) : j = 0 := by
    cases n with
    | part h => grind
    | @through _ k _ h n => exact (zero (by grind : Needs r 0 j)).elim
  have two {j : Nat} (n : Needs r 2 j) : j = 1 ∨ j = 0 := by
    cases n with
    | part h => grind
    | @through _ k _ h n => exact .inr (one (by grind))
  let p : Project r :=
    { has := fun i => i ≠ 2
      time := fun i => if i = 1 then 1 else 2
      content := fun i => if i = 0 then 7 else 0
      sources := by grind
      sound := fun i _ made => .inr ⟨0, by simp, .part (by grind), by grind⟩ }
  have arrived := Reach.first (r := r) (s := ⟨fun _ => 0, fun _ => 0, 0⟩) (p := p)
    (comes := fun i => i != 2) (time := p.time) (now := 2) (by simp)
    ⟨by simp [p], by grind, by simp, by grind, by simp⟩ (by simp [p])
  have made := arrived.build (i := 1) (now := 2) (by simp [r]) (fun j n => by
    obtain rfl := one n
    simp [UpToDate, Folder.after, p, parts]) (by simp [Folder.after])
  have linked := made.build (i := 2) (now := 2) (by simp [r]) (fun j n => by
    rcases two n with rfl | rfl <;> simp [UpToDate, Folder.after, Folder.put, p, parts])
    (by simp [Folder.put])
  refine ⟨r, p, _, linked, by simp [p], ?_, ?_, ?_, ?_⟩
  · rw [right_made (by simp [r])]; simp [p, r, right_source]
  · intro i
    by_cases h : i = 1
    · subst h; simp [UpToDate, Folder.after, Folder.put, p, parts]
    · by_cases h' : i = 2
      · subst h'; simp [UpToDate, Folder.after, Folder.put, parts]
      · simp [UpToDate, Folder.after, Folder.put, p, parts, h, h']
  · intro i source
    have : i ≠ 1 ∧ i ≠ 2 := by grind
    simp [Folder.after, Folder.put, this]
  · simp [Folder.after, Folder.put, p, r]

#print axioms never_stale
#print axioms can_build
