/-! A certified guard-resolution transformation of arbitrary finite CNF formulas. -/
set_option warningAsError true
namespace CertifiedCNF

abbrev Literal := Nat × Bool
abbrev Clause := List Literal
abbrev CNF := List Clause
abbrev Valuation := Nat → Bool

def evalLiteral (v : Valuation) (l : Literal) : Bool :=
  if l.2 then v l.1 else !(v l.1)

def evalClause (v : Valuation) : Clause → Bool
  | [] => false
  | l :: ls => evalLiteral v l || evalClause v ls

def Models (v : Valuation) (f : CNF) : Prop :=
  ∀ c, c ∈ f → evalClause v c = true

def Satisfiable (f : CNF) : Prop :=
  ∃ v, Models v f

structure Certificate where
  pivot : Nat
  body : Clause

def Certified (f : CNF) (rs : List Certificate) : Prop :=
  ∀ r, r ∈ rs →
    ((r.pivot, true) :: r.body) ∈ f ∧
    ((r.pivot, false) :: r.body) ∈ f

def augment (f : CNF) (rs : List Certificate) : CNF :=
  f ++ rs.map Certificate.body

-- Direct constructive list lemmas avoid dependencies from library rewriting.
private theorem memAppendLeft {α : Type} {x : α} {xs : List α}
    (ys : List α) (h : x ∈ xs) : x ∈ xs ++ ys := by
  induction h with
  | head as => exact List.Mem.head (as ++ ys)
  | tail b _ ih => exact List.Mem.tail b ih

private theorem memAppendSplit {α : Type} {x : α} (xs ys : List α)
    (h : x ∈ xs ++ ys) : x ∈ xs ∨ x ∈ ys := by
  induction xs with
  | nil => exact Or.inr h
  | cons a as ih =>
    change x ∈ a :: (as ++ ys) at h
    cases h with
    | head => exact Or.inl (List.Mem.head as)
    | tail _ ht =>
      cases ih ht with
      | inl hl => exact Or.inl (List.Mem.tail a hl)
      | inr hr => exact Or.inr hr

private theorem memMapWitness {α β : Type} (g : α → β)
    (xs : List α) {y : β} (h : y ∈ xs.map g) :
    ∃ a, a ∈ xs ∧ g a = y := by
  induction xs with
  | nil => cases h
  | cons a as ih =>
    change y ∈ g a :: as.map g at h
    cases h with
    | head => exact ⟨a, List.Mem.head as, rfl⟩
    | tail _ ht =>
      obtain ⟨b, hb, he⟩ := ih ht
      exact ⟨b, List.Mem.tail a hb, he⟩

theorem resolution_sound (v : Valuation) (g : Nat) (body : Clause)
    (hp : evalClause v ((g, true) :: body) = true)
    (hn : evalClause v ((g, false) :: body) = true) :
    evalClause v body = true := by
  cases h : v g with
  | false =>
    change (v g || evalClause v body) = true at hp
    rw [h] at hp
    exact hp
  | true =>
    change (!(v g) || evalClause v body) = true at hn
    rw [h] at hn
    exact hn

theorem augment_models_iff (f : CNF) (rs : List Certificate)
    (hcert : Certified f rs) (v : Valuation) :
    Models v (augment f rs) ↔ Models v f := by
  constructor
  · intro hm c hc
    apply hm c
    exact memAppendLeft (rs.map Certificate.body) hc
  · intro hm c hc
    change c ∈ f ++ rs.map Certificate.body at hc
    rcases memAppendSplit f (rs.map Certificate.body) hc with hold | hnew
    · exact hm c hold
    · obtain ⟨r, hr, heq⟩ := memMapWitness Certificate.body rs hnew
      subst c
      obtain ⟨hp, hn⟩ := hcert r hr
      exact resolution_sound v r.pivot r.body (hm _ hp) (hm _ hn)

theorem augment_sat_iff (f : CNF) (rs : List Certificate)
    (hcert : Certified f rs) :
    Satisfiable (augment f rs) ↔ Satisfiable f := by
  constructor
  · intro ⟨v, hv⟩
    exact ⟨v, (augment_models_iff f rs hcert v).mp hv⟩
  · intro ⟨v, hv⟩
    exact ⟨v, (augment_models_iff f rs hcert v).mpr hv⟩

#print axioms resolution_sound
#print axioms augment_models_iff
#print axioms augment_sat_iff

end CertifiedCNF
