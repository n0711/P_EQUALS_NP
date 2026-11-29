/-! A complete reference SAT algorithm with an explicit full-search work count. -/
set_option warningAsError true
namespace ReferenceSAT

inductive Bits : Nat → Type where
  | nil : Bits 0
  | cons : Bool → Bits n → Bits (n+1)

def lookup : Bits n → Nat → Bool
  | .nil, _ => false
  | .cons b _, 0 => b
  | .cons _ tail, k+1 => lookup tail k

abbrev Literal (n : Nat) := Fin n × Bool
abbrev CNF (n : Nat) := List (List (Literal n))

def evalLiteral (a : Bits n) (l : Literal n) : Bool :=
  if l.2 then lookup a l.1.val else !(lookup a l.1.val)

def evalClause (a : Bits n) : List (Literal n) → Bool
  | [] => false
  | l :: ls => evalLiteral a l || evalClause a ls

def evalCNF (a : Bits n) : CNF n → Bool
  | [] => true
  | c :: cs => evalClause a c && evalCNF a cs

-- First component counts predicate-evaluation leaves of the full binary tree.
-- This is a source-level work measure, not a machine-clock model.
def survey : (n : Nat) → (Bits n → Bool) → Nat × Bool
  | 0, p => (1, p .nil)
  | n+1, p =>
    let l := survey n (fun a => p (.cons false a))
    let r := survey n (fun a => p (.cons true a))
    (l.1 + r.1, l.2 || r.2)

private theorem or_true_iff (a b : Bool) :
    (a || b) = true ↔ a = true ∨ b = true := by
  cases a <;> cases b
  · constructor
    · intro h
      cases h
    · intro h
      cases h with
      | inl h => cases h
      | inr h => cases h
  · exact ⟨fun _ => Or.inr rfl, fun _ => rfl⟩
  · exact ⟨fun _ => Or.inl rfl, fun _ => rfl⟩
  · exact ⟨fun _ => Or.inl rfl, fun _ => rfl⟩

theorem survey_correct (n : Nat) : ∀ p : Bits n → Bool,
    (survey n p).2 = true ↔ ∃ a, p a = true := by
  induction n with
  | zero =>
    intro p
    constructor
    · intro h
      exact ⟨.nil, h⟩
    · intro ⟨a, h⟩
      cases a
      exact h
  | succ n ih =>
    intro p
    change ((survey n (fun a => p (.cons false a))).2 ||
      (survey n (fun a => p (.cons true a))).2) = true ↔ ∃ a, p a = true
    constructor
    · intro h
      cases (or_true_iff _ _).mp h with
      | inl hl =>
        obtain ⟨a, ha⟩ := (ih (fun a => p (.cons false a))).mp hl
        exact ⟨.cons false a, ha⟩
      | inr hr =>
        obtain ⟨a, ha⟩ := (ih (fun a => p (.cons true a))).mp hr
        exact ⟨.cons true a, ha⟩
    · intro ⟨a, ha⟩
      apply (or_true_iff _ _).mpr
      cases a with
      | cons b tail =>
        cases b with
        | false => exact Or.inl ((ih (fun a => p (.cons false a))).mpr ⟨tail, ha⟩)
        | true => exact Or.inr ((ih (fun a => p (.cons true a))).mpr ⟨tail, ha⟩)

theorem survey_count (n : Nat) : ∀ p : Bits n → Bool,
    (survey n p).1 = 2^n := by
  induction n with
  | zero => intro p; rfl
  | succ n ih =>
    intro p
    change (survey n (fun a => p (.cons false a))).1 +
      (survey n (fun a => p (.cons true a))).1 = 2^(n+1)
    rw [ih (fun a => p (.cons false a)), ih (fun a => p (.cons true a))]
    exact (Nat.mul_two (2^n)).symm.trans (Nat.pow_succ 2 n).symm

def solve (f : CNF n) : Nat × Bool :=
  survey n (fun a => evalCNF a f)

theorem solve_correct (f : CNF n) :
    (solve f).2 = true ↔ ∃ a : Bits n, evalCNF a f = true :=
  survey_correct n (fun a => evalCNF a f)

theorem solve_count (f : CNF n) : (solve f).1 = 2^n :=
  survey_count n (fun a => evalCNF a f)

#print axioms survey_correct
#print axioms survey_count
#print axioms solve_correct
#print axioms solve_count
end ReferenceSAT
