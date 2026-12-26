/-!
# Which addresses a guest can reach

`denied` is the list that the address filter gets. `allowed_iff` compares it with the public
register of special addresses, for every address there is: a guest reaches exactly what the register
calls globally reachable, without multicast (which is in another register) and without four
addresses or blocks that something nearby answers itself. `all_needed`: no entry of the list is
superfluous. `how_many`: what is left are 3,702,258,431 of 4,294,967,296 addresses.

Sources: iana.org/assignments/iana-ipv4-special-registry, read on 2026-12-25, and
learn.microsoft.com/azure/virtual-network/what-is-ip-address-168-63-129-16, read on 2026-12-26.
-/

def ip (a b c d : Nat) : Nat := ((a * 256 + b) * 256 + c) * 256 + d

/-- The addresses that share their first `bits` bits with `first`. -/
structure Block where
  first : Nat
  bits : Nat

def Block.size (b : Block) : Nat := 2 ^ (32 - b.bits)

abbrev Block.has (b : Block) (x : Nat) : Prop := b.first ≤ x ∧ x < b.first + 2 ^ (32 - b.bits)

/-- What the filter is given. The host's own public address comes on top of it. -/
def denied : List Block := [
  ⟨ip 0 0 0 0, 8⟩, ⟨ip 10 0 0 0, 8⟩, ⟨ip 100 64 0 0, 10⟩, ⟨ip 127 0 0 0, 8⟩,
  ⟨ip 168 63 129 16, 32⟩, ⟨ip 169 254 0 0, 16⟩, ⟨ip 172 16 0 0, 12⟩, ⟨ip 192 0 0 0, 24⟩,
  ⟨ip 192 0 2 0, 24⟩, ⟨ip 192 88 99 0, 24⟩, ⟨ip 192 168 0 0, 16⟩, ⟨ip 198 18 0 0, 15⟩,
  ⟨ip 198 51 100 0, 24⟩, ⟨ip 203 0 113 0, 24⟩, ⟨ip 224 0 0 0, 3⟩]

def Allowed (x : Nat) : Prop := ∀ b ∈ denied, ¬ b.has x

/-- The register: its blocks, the smallest first, and whether they are globally reachable. -/
def register : List (Block × Bool) := [
  (⟨ip 0 0 0 0, 32⟩, false), (⟨ip 192 0 0 8, 32⟩, false), (⟨ip 192 0 0 9, 32⟩, true),
  (⟨ip 192 0 0 10, 32⟩, true), (⟨ip 192 0 0 170, 32⟩, false), (⟨ip 192 0 0 171, 32⟩, false),
  (⟨ip 192 88 99 2, 32⟩, false), (⟨ip 255 255 255 255, 32⟩, false),
  (⟨ip 192 0 0 0, 29⟩, false),
  (⟨ip 192 0 0 0, 24⟩, false), (⟨ip 192 0 2 0, 24⟩, false), (⟨ip 192 31 196 0, 24⟩, true),
  (⟨ip 192 52 193 0, 24⟩, true), (⟨ip 192 175 48 0, 24⟩, true), (⟨ip 198 51 100 0, 24⟩, false),
  (⟨ip 203 0 113 0, 24⟩, false),
  (⟨ip 169 254 0 0, 16⟩, false), (⟨ip 192 168 0 0, 16⟩, false), (⟨ip 198 18 0 0, 15⟩, false),
  (⟨ip 172 16 0 0, 12⟩, false), (⟨ip 100 64 0 0, 10⟩, false),
  (⟨ip 0 0 0 0, 8⟩, false), (⟨ip 10 0 0 0, 8⟩, false), (⟨ip 127 0 0 0, 8⟩, false),
  (⟨ip 240 0 0 0, 4⟩, false)]

/-- The smallest block that has the address decides. An address in none of them is ordinary. -/
def reachable (x : Nat) : List (Block × Bool) → Bool
  | [] => true
  | (b, answer) :: rest => if b.has x then answer else reachable x rest

def multicast : Block := ⟨ip 224 0 0 0, 4⟩

/-- Asking a router to open a port, finding a relay, and an old way into IPv6: the nearest router
answers these. The register calls the first two reachable and says nothing about the third. The
last looks like any public address, but it is where a server rented from Microsoft gets its
settings, and passwords can be among them. -/
def nearby : List Block := [
  ⟨ip 192 0 0 9, 32⟩, ⟨ip 192 0 0 10, 32⟩, ⟨ip 192 88 99 0, 24⟩, ⟨ip 168 63 129 16, 32⟩]

theorem allowed_iff (x : Nat) (h : x < 2 ^ 32) :
    Allowed x ↔ reachable x register = true ∧ ¬ multicast.has x ∧ ∀ b ∈ nearby, ¬ b.has x := by
  simp only [Allowed, denied, nearby, multicast, List.forall_mem_cons, List.not_mem_nil,
    false_implies, implies_true, and_true, Block.has, ip, reachable, register]
  grind

/-- Nothing on the list is superfluous: without any one of the blocks, more would be reachable. -/
theorem all_needed : ∀ b ∈ denied, ∀ c ∈ denied, c.has b.first → c.first = b.first := by decide

/-! ## What this means -/

/-- The blocks from which a network at home or in an office takes its addresses. -/
theorem private_networks (x : Nat) (h : (Block.mk (ip 10 0 0 0) 8).has x ∨
    (Block.mk (ip 172 16 0 0) 12).has x ∨ (Block.mk (ip 192 168 0 0) 16).has x) : ¬ Allowed x := by
  intro allowed
  rcases h with h | h | h <;> exact allowed _ (by simp [denied]) h

/-- The addresses behind which a host talks to itself, its name service for example. -/
theorem the_host_itself (x : Nat) (h : (Block.mk (ip 127 0 0 0) 8).has x) : ¬ Allowed x :=
  fun allowed => allowed _ (by simp [denied]) h

/-- The block that Tailscale takes the addresses of a private network from. -/
theorem tailnet (x : Nat) (h : (Block.mk (ip 100 64 0 0) 10).has x) : ¬ Allowed x :=
  fun allowed => allowed _ (by simp [denied]) h

/-- Where a rented server asks who it is and which passwords it has. -/
theorem rented_server : ¬ Allowed (ip 169 254 169 254) ∧ ¬ Allowed (ip 168 63 129 16) := by
  simp [Allowed, denied, Block.has, ip]

/-- The name server that guests ask is not on the list. -/
theorem public_names : Allowed (ip 9 9 9 9) := by simp [Allowed, denied, Block.has, ip]

/-! ## How many there are -/

/-- How many of the `n` numbers from `start` on have a property. -/
def count (p : Nat → Bool) (start : Nat) : Nat → Nat
  | 0 => 0
  | n + 1 => count p start n + (p (start + n)).toNat

theorem count_add (p : Nat → Bool) (start m n : Nat) :
    count p start (m + n) = count p start m + count p (start + m) n := by
  induction n with
  | zero => rfl
  | succ n ih => rw [← Nat.add_assoc]; simp only [count, ih, Nat.add_assoc]

theorem count_congr {p q : Nat → Bool} {start n : Nat}
    (h : ∀ i < n, p (start + i) = q (start + i)) : count p start n = count q start n := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [count, h n (by omega), ih fun i hi => h i (by omega)]

theorem count_const (answer : Bool) (start n : Nat) :
    count (fun _ => answer) start n = answer.toNat * n := by
  induction n with
  | zero => rfl
  | succ n ih => simp only [count, ih, Nat.mul_succ]

/-- The blocks are in order between two numbers, and no two of them overlap. -/
def InOrder (start stop : Nat) : List Block → Prop
  | [] => start ≤ stop
  | b :: rest => start ≤ b.first ∧ InOrder (b.first + b.size) stop rest

theorem InOrder.le {start stop : Nat} {blocks : List Block} (h : InOrder start stop blocks) :
    start ≤ stop := by
  induction blocks generalizing start with
  | nil => exact h
  | cons b rest ih => have := ih h.2; have := h.1; omega

theorem InOrder.after {start stop : Nat} {blocks : List Block} (h : InOrder start stop blocks) :
    ∀ b ∈ blocks, start ≤ b.first := by
  induction blocks generalizing start with
  | nil => simp
  | cons b rest ih =>
    intro c hc
    rcases List.mem_cons.mp hc with rfl | hc
    · exact h.1
    · have := ih h.2 c hc; have := h.1; omega

/-- What no block has, and what the blocks have, is everything. -/
theorem count_outside {start stop : Nat} {blocks : List Block} (h : InOrder start stop blocks) :
    count (fun x => decide (∀ b ∈ blocks, ¬ b.has x)) start (stop - start) +
      (blocks.map Block.size).sum = stop - start := by
  induction blocks generalizing start with
  | nil =>
    rw [count_congr (q := fun _ => true) (by simp), count_const]; simp
  | cons b rest ih =>
    have first := h.1
    have last := h.2.le
    have rest_after := h.2.after
    have before : count (fun x => decide (∀ c ∈ b :: rest, ¬ c.has x)) start (b.first - start) =
        b.first - start := by
      rw [count_congr (q := fun _ => true), count_const]
      · simp
      · intro i hi
        simp only [decide_eq_true_eq, List.forall_mem_cons]
        exact ⟨by omega, fun c hc => by have := rest_after c hc; omega⟩
    have within : count (fun x => decide (∀ c ∈ b :: rest, ¬ c.has x)) b.first b.size = 0 := by
      rw [count_congr (q := fun _ => false), count_const]
      · simp
      · intro i hi
        simp only [decide_eq_false_iff_not, List.forall_mem_cons]
        exact fun none => none.1 ⟨by omega, by unfold Block.size at hi; omega⟩
    have beyond : count (fun x => decide (∀ c ∈ b :: rest, ¬ c.has x)) (b.first + b.size)
        (stop - (b.first + b.size)) =
        count (fun x => decide (∀ c ∈ rest, ¬ c.has x)) (b.first + b.size)
          (stop - (b.first + b.size)) := by
      refine count_congr fun i _ => ?_
      have outside : ¬ b.has (b.first + b.size + i) := by unfold Block.size; omega
      exact decide_eq_decide.mpr (List.forall_mem_cons.trans (and_iff_right outside))
    have parts : stop - start =
        (b.first - start) + (b.size + (stop - (b.first + b.size))) := by omega
    rw [parts, count_add, count_add, show start + (b.first - start) = b.first by omega, before,
      within, beyond]
    have := ih h.2
    simp only [List.map_cons, List.sum_cons]
    omega

/-- A guest can reach 3,702,258,431 of the 4,294,967,296 addresses. -/
theorem how_many : count (fun x => decide (∀ b ∈ denied, ¬ b.has x)) 0 (2 ^ 32) = 3702258431 := by
  have all := count_outside (start := 0) (stop := 2 ^ 32) (blocks := denied)
    (by simp [InOrder, denied, Block.size, ip])
  have closed : (denied.map Block.size).sum = 592708865 := by decide
  rw [closed, Nat.sub_zero] at all
  exact Nat.eq_sub_of_add_eq all

#print axioms allowed_iff
#print axioms all_needed
#print axioms private_networks
#print axioms the_host_itself
#print axioms tailnet
#print axioms rented_server
#print axioms public_names
#print axioms how_many
