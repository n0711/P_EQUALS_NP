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

theorem resolution_sound (v : Valuation) (g : Nat) (body : Clause)
    (hp : evalClause v ((g, true) :: body) = true)
    (hn : evalClause v ((g, false) :: body) = true) :
    evalClause v body = true := by
  cases h : v g with
  | false => simpa [evalClause, evalLiteral, h] using hp
  | true => simpa [evalClause, evalLiteral, h] using hn

theorem augment_models_iff (f : CNF) (rs : List Certificate)
    (hcert : Certified f rs) (v : Valuation) :
    Models v (augment f rs) ↔ Models v f := by
  constructor
  · intro hm c hc
    apply hm c
    exact List.mem_append.mpr (Or.inl hc)
  · intro hm c hc
    change c ∈ f ++ rs.map Certificate.body at hc
    rcases List.mem_append.mp hc with hold | hnew
    · exact hm c hold
    · obtain ⟨r, hr, heq⟩ := List.mem_map.mp hnew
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
