/-! Conditional complexity transfer. Costs must be justified by an operational
machine semantics before the result can be applied to real algorithms. -/
set_option warningAsError true
namespace ComplexityBridge

inductive Poly where
  | constant : Nat → Poly
  | input : Poly
  | add : Poly → Poly → Poly
  | mul : Poly → Poly → Poly

def Poly.eval : Poly → Nat → Nat
  | .constant c, _ => c
  | .input, n => n
  | .add p q, n => p.eval n + q.eval n
  | .mul p q, n => p.eval n * q.eval n

def Poly.subst : Poly → Poly → Poly
  | .constant c, _ => .constant c
  | .input, q => q
  | .add p r, q => .add (p.subst q) (r.subst q)
  | .mul p r, q => .mul (p.subst q) (r.subst q)

theorem eval_subst (p q : Poly) (n : Nat) :
    (p.subst q).eval n = p.eval (q.eval n) := by
  induction p with
  | constant c => rfl
  | input => rfl
  | add a b ha hb =>
    change (a.subst q).eval n + (b.subst q).eval n =
      a.eval (q.eval n) + b.eval (q.eval n)
    rw [ha, hb]
  | mul a b ha hb =>
    change (a.subst q).eval n * (b.subst q).eval n =
      a.eval (q.eval n) * b.eval (q.eval n)
    rw [ha, hb]

theorem eval_monotone (p : Poly) {m n : Nat} (h : m ≤ n) :
    p.eval m ≤ p.eval n := by
  induction p with
  | constant c => exact Nat.le_refl c
  | input => exact h
  | add a b ha hb => exact Nat.add_le_add ha hb
  | mul a b ha hb => exact Nat.mul_le_mul ha hb

abbrev Word := List Bool
abbrev Language := Word → Prop

/-- Conditional closure of correctness and polynomial cost under composition.
The supplied cost functions and bounds are hypotheses, not machine models. -/
theorem polynomial_transfer
    (L S : Language) (reduce : Word → Word) (decide : Word → Bool)
    (reduceCost decideCost : Word → Nat)
    (reductionTime outputSize decisionTime : Poly)
    (correctReduction : ∀ x, L x ↔ S (reduce x))
    (correctDecision : ∀ y, decide y = true ↔ S y)
    (boundReduction : ∀ x, reduceCost x ≤ reductionTime.eval x.length)
    (boundSize : ∀ x, (reduce x).length ≤ outputSize.eval x.length)
    (boundDecision : ∀ y, decideCost y ≤ decisionTime.eval y.length) :
    ∃ p : Poly, ∀ x,
      (decide (reduce x) = true ↔ L x) ∧
      reduceCost x + decideCost (reduce x) ≤ p.eval x.length := by
  refine ⟨.add reductionTime (decisionTime.subst outputSize), ?_⟩
  intro x
  constructor
  · exact (correctDecision (reduce x)).trans (correctReduction x).symm
  · change reduceCost x + decideCost (reduce x) ≤
      reductionTime.eval x.length + (decisionTime.subst outputSize).eval x.length
    rw [eval_subst]
    exact Nat.add_le_add (boundReduction x)
      (Nat.le_trans (boundDecision (reduce x))
        (eval_monotone decisionTime (boundSize x)))

/-- The logical last step of Cook--Levin, with every premise exposed.
This does not formalize the machine definitions of P, NP, or reductions. -/
theorem class_collapse_of_complete_in_P
    (P NP : Language → Prop) (Reduces : Language → Language → Prop)
    (SAT : Language)
    (pSubsetNP : ∀ L, P L → NP L)
    (completeSAT : ∀ L, NP L → Reduces L SAT)
    (closureP : ∀ L S, Reduces L S → P S → P L)
    (satInP : P SAT) :
    ∀ L, P L ↔ NP L := by
  intro L
  exact ⟨pSubsetNP L, fun h => closureP L SAT (completeSAT L h) satInP⟩

#print axioms eval_subst
#print axioms eval_monotone
#print axioms polynomial_transfer
#print axioms class_collapse_of_complete_in_P

end ComplexityBridge
