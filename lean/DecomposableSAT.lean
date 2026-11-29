/-! Satisfiability of decomposable negation-normal-form trees.
A conjunction is decomposable when its children use disjoint variables.
This does not assert an efficient compilation from arbitrary CNF. -/
set_option warningAsError true
namespace DecomposableSAT

abbrev Valuation := Nat → Bool
inductive Expr where
  | bot
  | top
  | lit (x : Nat) (positive : Bool)
  | conj (a b : Expr)
  | disj (a b : Expr)

def vars : Expr → List Nat
  | .bot | .top => []
  | .lit x _ => [x]
  | .conj a b | .disj a b => vars a ++ vars b

def eval (v : Valuation) : Expr → Bool
  | .bot => false
  | .top => true
  | .lit x p => if p then v x else !(v x)
  | .conj a b => eval v a && eval v b
  | .disj a b => eval v a || eval v b

def Sat (e : Expr) : Prop := ∃ v : Valuation, eval v e = true

def Decomposable : Expr → Prop
  | .bot | .top | .lit _ _ => True
  | .disj a b => Decomposable a ∧ Decomposable b
  | .conj a b => Decomposable a ∧ Decomposable b ∧
      (∀ x, x ∈ vars a → x ∉ vars b)

def decideSat : Expr → Bool
  | .bot => false
  | .top | .lit _ _ => true
  | .conj a b => decideSat a && decideSat b
  | .disj a b => decideSat a || decideSat b

theorem eval_agree (e : Expr) (v w : Valuation)
    (h : ∀ x, x ∈ vars e → v x = w x) : eval v e = eval w e := by
  induction e with
  | bot => rfl
  | top => rfl
  | lit x p =>
    have he := h x (by simp [vars])
    simp [eval, he]
  | conj a b ia ib =>
    have ha := ia (fun x hx => h x (List.mem_append.mpr (Or.inl hx)))
    have hb := ib (fun x hx => h x (List.mem_append.mpr (Or.inr hx)))
    simp only [eval, ha, hb]
  | disj a b ia ib =>
    have ha := ia (fun x hx => h x (List.mem_append.mpr (Or.inl hx)))
    have hb := ib (fun x hx => h x (List.mem_append.mpr (Or.inr hx)))
    simp only [eval, ha, hb]

theorem conjunction_sat_iff (a b : Expr)
    (hd : ∀ x, x ∈ vars a → x ∉ vars b) :
    Sat (.conj a b) ↔ Sat a ∧ Sat b := by
  constructor
  · intro ⟨v,h⟩
    change (eval v a && eval v b) = true at h
    rw [Bool.and_eq_true] at h
    exact ⟨⟨v,h.1⟩,⟨v,h.2⟩⟩
  · intro ⟨⟨v,hv⟩,⟨w,hw⟩⟩
    let u : Valuation := fun x => if x ∈ vars a then v x else w x
    have ha : eval u a = eval v a :=
      eval_agree a u v (fun x hx => by simp [u,hx])
    have hb : eval u b = eval w b := by
      apply eval_agree b u w
      intro x hx
      have hn : x ∉ vars a := fun h => hd x h hx
      simp [u,hn]
    exact ⟨u, by simp [eval,ha,hb,hv,hw]⟩

theorem disjunction_sat_iff (a b : Expr) :
    Sat (.disj a b) ↔ Sat a ∨ Sat b := by
  constructor
  · intro ⟨v,h⟩
    change (eval v a || eval v b) = true at h
    rw [Bool.or_eq_true] at h
    rcases h with ha | hb
    · exact Or.inl ⟨v,ha⟩
    · exact Or.inr ⟨v,hb⟩
  · intro h
    rcases h with ⟨v,hv⟩ | ⟨v,hv⟩
    · exact ⟨v, by simp [eval,hv]⟩
    · exact ⟨v, by simp [eval,hv]⟩

theorem decide_correct (e : Expr) (hd : Decomposable e) :
    decideSat e = true ↔ Sat e := by
  induction e with
  | bot =>
    constructor
    · intro h; cases h
    · intro ⟨v,h⟩; cases h
  | top =>
    exact ⟨fun _ => ⟨fun _ => false,rfl⟩, fun _ => rfl⟩
  | lit x p =>
    constructor
    · intro _
      exact ⟨fun _ => p, by cases p <;> rfl⟩
    · intro _; rfl
  | conj a b ia ib =>
    obtain ⟨ha,hb,hs⟩ := hd
    change (decideSat a && decideSat b) = true ↔ Sat (.conj a b)
    rw [Bool.and_eq_true, ia ha, ib hb, conjunction_sat_iff a b hs]
  | disj a b ia ib =>
    obtain ⟨ha,hb⟩ := hd
    change (decideSat a || decideSat b) = true ↔ Sat (.disj a b)
    rw [Bool.or_eq_true, ia ha, ib hb, disjunction_sat_iff]

def nodes : Expr → Nat
  | .bot | .top | .lit _ _ => 1
  | .conj a b | .disj a b => nodes a + nodes b + 1

-- Full tree traversal with one counted visit per node (not bit-machine time).
def countedDecide : Expr → Nat × Bool
  | .bot => (1,false)
  | .top | .lit _ _ => (1,true)
  | .conj a b =>
    let x := countedDecide a
    let y := countedDecide b
    (x.1 + y.1 + 1, x.2 && y.2)
  | .disj a b =>
    let x := countedDecide a
    let y := countedDecide b
    (x.1 + y.1 + 1, x.2 || y.2)

theorem counted_exact (e : Expr) :
    countedDecide e = (nodes e, decideSat e) := by
  induction e with
  | bot => rfl
  | top => rfl
  | lit x p => rfl
  | conj a b ia ib => simp [countedDecide,nodes,decideSat,ia,ib]
  | disj a b ia ib => simp [countedDecide,nodes,decideSat,ia,ib]

theorem overlap_counterexample :
    decideSat (.conj (.lit 0 true) (.lit 0 false)) = true ∧
      ¬ Sat (.conj (.lit 0 true) (.lit 0 false)) := by
  constructor
  · rfl
  · intro ⟨v,h⟩
    cases hv : v 0 <;> simp [eval,hv] at h

#print axioms eval_agree
#print axioms conjunction_sat_iff
#print axioms disjunction_sat_iff
#print axioms decide_correct
#print axioms counted_exact
#print axioms overlap_counterexample
end DecomposableSAT
