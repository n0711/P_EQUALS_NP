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
/- A SAT-only compiler is no easier than the decision problem:
   any correct Boolean decider can output a single constant node. -/
def constantExpr (b : Bool) : Expr := if b then .top else .bot

theorem constant_decomposable (b : Bool) : Decomposable (constantExpr b) := by
  cases b <;> exact True.intro

theorem constant_size (b : Bool) : nodes (constantExpr b) = 1 := by
  cases b <;> rfl

theorem constant_decision (b : Bool) : decideSat (constantExpr b) = b := by
  cases b <;> rfl

theorem compiler_to_decider (compile : Expr → Expr)
    (hd : ∀ e, Decomposable (compile e))
    (hs : ∀ e, Sat (compile e) ↔ Sat e) :
    ∀ e, decideSat (compile e) = true ↔ Sat e :=
  fun e => (decide_correct (compile e) (hd e)).trans (hs e)

theorem decider_to_constant_compiler (d : Expr → Bool)
    (h : ∀ e, d e = true ↔ Sat e) :
    ∀ e, Decomposable (constantExpr (d e)) ∧
      (Sat (constantExpr (d e)) ↔ Sat e) ∧
      nodes (constantExpr (d e)) = 1 := by
  intro e
  have hd := constant_decomposable (d e)
  refine ⟨hd, ?_, constant_size (d e)⟩
  have hc := decide_correct (constantExpr (d e)) hd
  rw [constant_decision] at hc
  exact hc.symm.trans (h e)

-- A constructive restriction operation for bounded backdoor search.
def assign (v : Valuation) (x : Nat) (b : Bool) : Valuation :=
  fun y => if y = x then b else v y

def restrict (x : Nat) (b : Bool) : Expr → Expr
  | .bot => .bot
  | .top => .top
  | .lit y p => if y = x then constantExpr (if p then b else !b) else .lit y p
  | .conj a c => .conj (restrict x b a) (restrict x b c)
  | .disj a c => .disj (restrict x b a) (restrict x b c)

theorem restriction_correct (x : Nat) (b : Bool) (v : Valuation) (e : Expr) :
    eval v (restrict x b e) = eval (assign v x b) e := by
  induction e with
  | bot => rfl
  | top => rfl
  | lit y p =>
    by_cases h : y = x
    · subst y
      cases p <;> cases b <;> simp [restrict, constantExpr, eval, assign]
    · simp [restrict, eval, assign, h]
  | conj a c ia ic => simp [restrict, eval, ia, ic]
  | disj a c ia ic => simp [restrict, eval, ia, ic]

theorem restriction_sat_split (x : Nat) (e : Expr) :
    Sat e ↔ Sat (restrict x false e) ∨ Sat (restrict x true e) := by
  constructor
  · intro ⟨v,h⟩
    have he : assign v x (v x) = v := by
      funext y
      by_cases hy : y = x
      · subst y; simp [assign]
      · simp [assign,hy]
    have hr := restriction_correct x (v x) v e
    rw [he,h] at hr
    cases hb : v x with
    | false => rw [hb] at hr; exact Or.inl ⟨v,hr⟩
    | true => rw [hb] at hr; exact Or.inr ⟨v,hr⟩
  · intro h
    rcases h with ⟨v,hv⟩ | ⟨v,hv⟩
    · exact ⟨assign v x false, (restriction_correct x false v e).symm.trans hv⟩
    · exact ⟨assign v x true, (restriction_correct x true v e).symm.trans hv⟩

def disjointCheck : List Nat → List Nat → Bool
  | [], _ => true
  | x :: xs, ys => if x ∈ ys then false else disjointCheck xs ys

theorem disjoint_correct (xs ys : List Nat) :
    disjointCheck xs ys = true ↔ ∀ x, x ∈ xs → x ∉ ys := by
  induction xs with
  | nil => simp [disjointCheck]
  | cons x xs ih =>
    by_cases h : x ∈ ys
    · simp only [disjointCheck, if_pos h]
      constructor
      · intro hf; cases hf
      · intro hc
        exact False.elim (hc x (by simp) h)
    · simp only [disjointCheck, if_neg h]
      constructor
      · intro hc y hy
        rcases List.mem_cons.mp hy with he | ht
        · subst y; exact h
        · exact (ih.mp hc) y ht
      · intro hc
        exact ih.mpr (fun y hy => hc y (List.mem_cons.mpr (Or.inr hy)))

def checkDecomposable : Expr → Bool
  | .bot | .top | .lit _ _ => true
  | .conj a b => (checkDecomposable a && checkDecomposable b) && disjointCheck (vars a) (vars b)
  | .disj a b => checkDecomposable a && checkDecomposable b

theorem check_decomposable_correct (e : Expr) :
    checkDecomposable e = true ↔ Decomposable e := by
  induction e with
  | bot => simp [checkDecomposable,Decomposable]
  | top => simp [checkDecomposable,Decomposable]
  | lit x p => simp [checkDecomposable,Decomposable]
  | conj a b ia ib =>
    simp only [checkDecomposable, Decomposable, Bool.and_eq_true, ia, ib, disjoint_correct]
    exact ⟨fun h => ⟨h.1.1,h.1.2,h.2⟩, fun h => ⟨⟨h.1,h.2.1⟩,h.2.2⟩⟩
  | disj a b ia ib => simp [checkDecomposable,Decomposable,ia,ib]

-- The caller supplies a candidate strong backdoor.
-- none means the proposed variables did not make all leaves decomposable.
def solveBackdoor : List Nat → Expr → Option Bool
  | [], e => if checkDecomposable e then some (decideSat e) else none
  | x :: xs, e =>
    match solveBackdoor xs (restrict x false e), solveBackdoor xs (restrict x true e) with
    | some a, some b => some (a || b)
    | _, _ => none

theorem backdoor_sound (xs : List Nat) (e : Expr) (b : Bool)
    (h : solveBackdoor xs e = some b) : b = true ↔ Sat e := by
  induction xs generalizing e b with
  | nil =>
    by_cases hc : checkDecomposable e = true
    · simp [solveBackdoor,hc] at h
      subst b
      exact decide_correct e ((check_decomposable_correct e).mp hc)
    · simp [solveBackdoor,hc] at h
  | cons x xs ih =>
    cases h0 : solveBackdoor xs (restrict x false e) with
    | none => simp [solveBackdoor,h0] at h
    | some a =>
      cases h1 : solveBackdoor xs (restrict x true e) with
      | none => simp [solveBackdoor,h0,h1] at h
      | some c =>
        simp [solveBackdoor,h0,h1] at h
        subst b
        rw [Bool.or_eq_true, ih _ _ h0, ih _ _ h1, restriction_sat_split x e]

#print axioms constant_decomposable
#print axioms constant_size
#print axioms constant_decision
#print axioms compiler_to_decider
#print axioms decider_to_constant_compiler
#print axioms restriction_correct
#print axioms restriction_sat_split
#print axioms disjoint_correct
#print axioms check_decomposable_correct
#print axioms backdoor_sound

/- A lower bound for raw syntactic backdoors, without simplification.
Each independent gadget has one repeated pivot and two private literals. -/
def gadget (i : Nat) : Expr :=
  .conj (.disj (.lit (3*i) true) (.lit (3*i+1) true))
        (.disj (.lit (3*i) false) (.lit (3*i+2) true))

def gadgetFamily : Nat → Expr
  | 0 => .top
  | n+1 => .conj (gadget n) (gadgetFamily n)

def allFalse (xs : List Nat) (e : Expr) : Expr :=
  match xs with
  | [] => e
  | x :: tail => allFalse tail (restrict x false e)

theorem all_false_conj (xs : List Nat) (a b : Expr) :
    allFalse xs (.conj a b) = .conj (allFalse xs a) (allFalse xs b) := by
  induction xs generalizing a b with
  | nil => rfl
  | cons x xs ih =>
    exact ih (restrict x false a) (restrict x false b)

theorem all_false_disj (xs : List Nat) (a b : Expr) :
    allFalse xs (.disj a b) = .disj (allFalse xs a) (allFalse xs b) := by
  induction xs generalizing a b with
  | nil => rfl
  | cons x xs ih =>
    exact ih (restrict x false a) (restrict x false b)

theorem all_false_unassigned (xs : List Nat) (y : Nat) (p : Bool)
    (h : y ∉ xs) : allFalse xs (.lit y p) = .lit y p := by
  induction xs with
  | nil => rfl
  | cons x xs ih =>
    have hne : y ≠ x := fun he => h (List.mem_cons.mpr (Or.inl he))
    have ht : y ∉ xs := fun hm => h (List.mem_cons.mpr (Or.inr hm))
    simp only [allFalse, restrict, if_neg hne]
    exact ih ht

theorem backdoor_all_false (xs : List Nat) (e : Expr) (b : Bool)
    (h : solveBackdoor xs e = some b) : Decomposable (allFalse xs e) := by
  induction xs generalizing e b with
  | nil =>
    by_cases hc : checkDecomposable e = true
    · exact (check_decomposable_correct e).mp hc
    · simp [solveBackdoor,hc] at h
  | cons x xs ih =>
    cases h0 : solveBackdoor xs (restrict x false e) with
    | none => simp [solveBackdoor,h0] at h
    | some a => exact ih _ _ h0

theorem gadget_requires_pivot (xs : List Nat) (i : Nat)
    (hd : Decomposable (allFalse xs (gadget i))) : 3*i ∈ xs := by
  by_cases hn : 3*i ∈ xs
  · exact hn
  · exfalso
    unfold gadget at hd
    rw [all_false_conj, all_false_disj, all_false_disj,
      all_false_unassigned xs (3*i) true hn,
      all_false_unassigned xs (3*i) false hn] at hd
    have hh := hd.2.2 (3*i)
    apply hh
    · simp [vars]
    · simp [vars]

theorem family_requires_pivots (n : Nat) (xs : List Nat)
    (hd : Decomposable (allFalse xs (gadgetFamily n))) :
    ∀ i, i < n → 3*i ∈ xs := by
  induction n with
  | zero => intro i hi; omega
  | succ n ih =>
    rw [gadgetFamily, all_false_conj] at hd
    intro i hi
    by_cases he : i = n
    · subst i; exact gadget_requires_pivot xs n hd.1
    · exact ih hd.2.1 i (by omega)

def removeOne (x : Nat) : List Nat → List Nat
  | [] => []
  | y :: ys => if x = y then ys else y :: removeOne x ys

theorem remove_one_length (x : Nat) (xs : List Nat) (h : x ∈ xs) :
    (removeOne x xs).length + 1 = xs.length := by
  induction xs with
  | nil => cases h
  | cons y ys ih =>
    by_cases he : x = y
    · simp [removeOne,he]
    · have ht : x ∈ ys := by
        rcases List.mem_cons.mp h with hh | hh
        · exact False.elim (he hh)
        · exact hh
      simp only [removeOne,if_neg he,List.length_cons]
      have hh := ih ht
      omega

theorem remove_one_other (x y : Nat) (xs : List Nat)
    (hne : y ≠ x) (h : y ∈ xs) : y ∈ removeOne x xs := by
  induction xs with
  | nil => cases h
  | cons z zs ih =>
    by_cases he : x = z
    · subst z
      simp only [removeOne,if_pos rfl]
      rcases List.mem_cons.mp h with hh | hh
      · exact False.elim (hne hh)
      · exact hh
    · simp only [removeOne,if_neg he]
      rcases List.mem_cons.mp h with hh | hh
      · exact List.mem_cons.mpr (Or.inl hh)
      · exact List.mem_cons.mpr (Or.inr (ih hh))

theorem pivot_cover_length (n : Nat) (xs : List Nat)
    (h : ∀ i, i < n → 3*i ∈ xs) : n ≤ xs.length := by
  induction n generalizing xs with
  | zero => exact Nat.zero_le _
  | succ n ih =>
    have hm := h n (by omega)
    have ht : ∀ i, i < n → 3*i ∈ removeOne (3*n) xs := by
      intro i hi
      apply remove_one_other
      · omega
      · exact h i (by omega)
    have hl := ih (removeOne (3*n) xs) ht
    have hr := remove_one_length (3*n) xs hm
    omega

theorem family_backdoor_lower_bound (n : Nat) (xs : List Nat) (b : Bool)
    (h : solveBackdoor xs (gadgetFamily n) = some b) : n ≤ xs.length :=
  pivot_cover_length n xs (family_requires_pivots n xs (backdoor_all_false xs _ b h))

theorem gadget_family_size (n : Nat) : nodes (gadgetFamily n) = 8*n+1 := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp [gadgetFamily,gadget,nodes,ih]
    omega

#print axioms all_false_conj
#print axioms all_false_disj
#print axioms all_false_unassigned
#print axioms backdoor_all_false
#print axioms gadget_requires_pivot
#print axioms family_requires_pivots
#print axioms remove_one_length
#print axioms remove_one_other
#print axioms pivot_cover_length
#print axioms family_backdoor_lower_bound
#print axioms gadget_family_size

end DecomposableSAT
