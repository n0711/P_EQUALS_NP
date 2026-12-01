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
  deriving DecidableEq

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

/- Static recursive splitting of syntactically exposed independent conjunctions.
   The selector supplies local backdoors. No graph partition or dynamic splitting
   inside a backdoor search is claimed here. -/
def combineAnswers (a b : Option Bool) : Option Bool :=
  match a, b with
  | some x, some y => some (x && y)
  | _, _ => none

def solveLocal (choose : Expr → List Nat) : Expr → Option Bool
  | .conj a b =>
    if disjointCheck (vars a) (vars b) then
      combineAnswers (solveLocal choose a) (solveLocal choose b)
    else solveBackdoor (choose (.conj a b)) (.conj a b)
  | e => solveBackdoor (choose e) e

theorem local_sound (choose : Expr → List Nat) (e : Expr) (b : Bool)
    (h : solveLocal choose e = some b) : b = true ↔ Sat e := by
  induction e generalizing b with
  | bot => exact backdoor_sound _ _ _ h
  | top => exact backdoor_sound _ _ _ h
  | lit x p => exact backdoor_sound _ _ _ h
  | disj a c ia ic => exact backdoor_sound _ _ _ h
  | conj a c ia ic =>
    by_cases hd : disjointCheck (vars a) (vars c) = true
    · simp only [solveLocal, hd, if_true] at h
      cases ha : solveLocal choose a with
      | none => simp [combineAnswers,ha] at h
      | some x =>
        cases hc : solveLocal choose c with
        | none => simp [combineAnswers,ha,hc] at h
        | some y =>
          simp [combineAnswers,ha,hc] at h
          subst b
          rw [Bool.and_eq_true, ia _ ha, ic _ hc,
            conjunction_sat_iff a c ((disjoint_correct _ _).mp hd)]
    · simp [solveLocal,hd] at h
      exact backdoor_sound _ _ _ h

-- Full assignment-leaf budget: counts all leaves of each proposed local search.
-- Not a runtime claim; the actual solver may fail early.
def leafBudget (choose : Expr → List Nat) : Expr → Nat
  | .conj a b =>
    if disjointCheck (vars a) (vars b) then
      leafBudget choose a + leafBudget choose b
    else 2 ^ (choose (.conj a b)).length
  | e => 2 ^ (choose e).length

def firstPivot (e : Expr) : List Nat := (vars e).take 1

theorem gadget_vars (i : Nat) : vars (gadget i) = [3*i,3*i+1,3*i,3*i+2] := rfl

theorem family_vars_below (n x : Nat) (h : x ∈ vars (gadgetFamily n)) :
    x < 3*n := by
  induction n with
  | zero => simp [gadgetFamily,vars] at h
  | succ n ih =>
    change x ∈ vars (gadget n) ++ vars (gadgetFamily n) at h
    rcases List.mem_append.mp h with hg | hf
    · rw [gadget_vars] at hg
      simp only [List.mem_cons, List.not_mem_nil, or_false] at hg
      rcases hg with he | he | he | he <;> omega
    · have ht := ih hf
      omega

theorem gadget_independent (n : Nat) :
    disjointCheck (vars (gadget n)) (vars (gadgetFamily n)) = true := by
  apply (disjoint_correct _ _).mpr
  intro x hx hy
  have hh := family_vars_below n x hy
  rw [gadget_vars] at hx
  simp only [List.mem_cons,List.not_mem_nil,or_false] at hx
  rcases hx with he | he | he | he <;> omega

theorem gadget_local_result (i : Nat) :
    solveLocal firstPivot (gadget i) = some true := by
  have h1 : 3*i+1 ≠ 3*i := by omega
  have h2 : 3*i+2 ≠ 3*i := by omega
  have h3 : 3*i+1 ≠ 3*i+2 := by omega
  simp [gadget,solveLocal,firstPivot,vars,disjointCheck,solveBackdoor,
    restrict,constantExpr,checkDecomposable,decideSat,h1,h2,h3]

theorem gadget_local_budget (i : Nat) :
    leafBudget firstPivot (gadget i) = 2 := by
  simp [gadget,leafBudget,firstPivot,vars,disjointCheck]

theorem family_local_result (n : Nat) :
    solveLocal firstPivot (gadgetFamily n) = some true := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp [gadgetFamily,solveLocal,gadget_independent n,
      gadget_local_result n,ih,combineAnswers]

theorem family_local_budget (n : Nat) :
    leafBudget firstPivot (gadgetFamily n) = 2*n+1 := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp [gadgetFamily,leafBudget,gadget_independent n,gadget_local_budget n,ih]
    omega

-- One extra clause joins all gadgets through their pivots.
def linkClause : Nat → Expr
  | 0 => .bot
  | n+1 => .disj (.lit (3*n) true) (linkClause n)

def linkedFamily (n : Nat) : Expr := .conj (gadgetFamily n) (linkClause n)

theorem linked_root_overlap (n : Nat) :
    disjointCheck (vars (gadgetFamily (n+1))) (vars (linkClause (n+1))) = false := by
  cases h : disjointCheck (vars (gadgetFamily (n+1))) (vars (linkClause (n+1))) with
  | false => rfl
  | true =>
    have hd := (disjoint_correct _ _).mp h
    exfalso
    apply hd (3*n)
    · simp [gadgetFamily,vars,gadget]
    · simp [linkClause,vars]

theorem linked_global_lower_bound (n : Nat) (xs : List Nat) (b : Bool)
    (h : solveBackdoor xs (linkedFamily n) = some b) : n ≤ xs.length := by
  have hd := backdoor_all_false xs _ b h
  rw [linkedFamily, all_false_conj] at hd
  exact pivot_cover_length n xs (family_requires_pivots n xs hd.1)

theorem linked_local_lower_bound (choose : Expr → List Nat) (n : Nat) (b : Bool)
    (h : solveLocal choose (linkedFamily (n+1)) = some b) :
    n+1 ≤ (choose (linkedFamily (n+1))).length := by
  have hh : solveBackdoor (choose (linkedFamily (n+1))) (linkedFamily (n+1)) = some b := by
    simpa [linkedFamily,solveLocal,linked_root_overlap n] using h
  exact linked_global_lower_bound (n+1) _ b hh

#print axioms local_sound
#print axioms gadget_vars
#print axioms family_vars_below
#print axioms gadget_independent
#print axioms gadget_local_result
#print axioms gadget_local_budget
#print axioms family_local_result
#print axioms family_local_budget
#print axioms linked_root_overlap
#print axioms linked_global_lower_bound
#print axioms linked_local_lower_bound

/- Dynamic splitting and branch simplification. Fuel bounds recursion depth.
   A missing result is inconclusive, never an UNSAT certificate. -/
def smartAnd (a b : Expr) : Expr :=
  match a, b with
  | .bot, _ | _, .bot => .bot
  | .top, e | e, .top => e
  | a, b => .conj a b

def smartOr (a b : Expr) : Expr :=
  match a, b with
  | .top, _ | _, .top => .top
  | .bot, e | e, .bot => e
  | a, b => .disj a b

theorem smart_and_correct (v : Valuation) (a b : Expr) :
    eval v (smartAnd a b) = (eval v a && eval v b) := by
  cases a <;> cases b <;> simp [smartAnd,eval]

theorem smart_or_correct (v : Valuation) (a b : Expr) :
    eval v (smartOr a b) = (eval v a || eval v b) := by
  cases a <;> cases b <;> simp [smartOr,eval]

def simplify : Expr → Expr
  | .conj a b => smartAnd (simplify a) (simplify b)
  | .disj a b => smartOr (simplify a) (simplify b)
  | e => e

theorem simplify_correct (v : Valuation) (e : Expr) :
    eval v (simplify e) = eval v e := by
  induction e with
  | bot => rfl
  | top => rfl
  | lit x p => rfl
  | conj a b ia ib => simp [simplify,smart_and_correct,ia,ib,eval]
  | disj a b ia ib => simp [simplify,smart_or_correct,ia,ib,eval]

theorem simplify_sat_iff (e : Expr) : Sat (simplify e) ↔ Sat e := by
  constructor
  · intro ⟨v,h⟩
    exact ⟨v,(simplify_correct v e).symm.trans h⟩
  · intro ⟨v,h⟩
    exact ⟨v,(simplify_correct v e).trans h⟩

def combineBranches (a b : Option Bool) : Option Bool :=
  match a,b with
  | some x, some y => some (x || y)
  | _, _ => none

-- Separate the choice of action from its execution to expose the proof obligations.
inductive Action where
  | terminal (b : Bool)
  | split (a b : Expr)
  | branch (x : Nat)
  | stuck

def branchFrom : List Nat → Action
  | x :: _ => .branch x
  | [] => .stuck

def selectFallback : Expr → Action
  | .conj a b =>
    if disjointCheck (vars a) (vars b) then .split a b
    else branchFrom (vars (.conj a b))
  | e => branchFrom (vars e)

def selectAction (e : Expr) : Action :=
  if checkDecomposable e then .terminal (decideSat e)
  else selectFallback e

def Action.Valid (e : Expr) : Action → Prop
  | .terminal b => b = true ↔ Sat e
  | .split a b => Sat e ↔ Sat a ∧ Sat b
  | .branch _ | .stuck => True

private theorem branch_from_valid (e : Expr) (xs : List Nat) :
    (branchFrom xs).Valid e := by
  cases xs <;> exact True.intro

private theorem fallback_valid (e : Expr) : (selectFallback e).Valid e := by
  cases e with
  | conj a b =>
    change (if disjointCheck (vars a) (vars b) = true then Action.split a b
      else branchFrom (vars (.conj a b))).Valid (.conj a b)
    by_cases hd : disjointCheck (vars a) (vars b) = true
    · rw [if_pos hd]
      exact conjunction_sat_iff a b ((disjoint_correct _ _).mp hd)
    · rw [if_neg hd]
      exact branch_from_valid _ _
  | bot => exact True.intro
  | top => exact True.intro
  | lit x p => exact True.intro
  | disj a b => exact branch_from_valid (.disj a b) (vars (.disj a b))

theorem select_action_valid (e : Expr) : (selectAction e).Valid e := by
  unfold selectAction
  by_cases h : checkDecomposable e = true
  · rw [if_pos h]
    exact decide_correct e ((check_decomposable_correct e).mp h)
  · rw [if_neg h]
    exact fallback_valid e

def solveDynamic : Nat → Expr → Option Bool
  | 0, e => if checkDecomposable e then some (decideSat e) else none
  | n+1, e =>
    match selectAction e with
    | .terminal b => some b
    | .split a b => combineAnswers (solveDynamic n a) (solveDynamic n b)
    | .branch x => combineBranches
        (solveDynamic n (simplify (restrict x false e)))
        (solveDynamic n (simplify (restrict x true e)))
    | .stuck => none

theorem dynamic_sound (n : Nat) (e : Expr) (b : Bool)
    (h : solveDynamic n e = some b) : b = true ↔ Sat e := by
  induction n generalizing e b with
  | zero =>
    exact backdoor_sound [] e b h
  | succ n ih =>
    have hv := select_action_valid e
    cases ha : selectAction e with
    | terminal c =>
      rw [ha] at hv
      simp [solveDynamic,ha] at h
      subst b
      exact hv
    | stuck => simp [solveDynamic,ha] at h
    | split a c =>
      rw [ha] at hv
      cases h0 : solveDynamic n a with
      | none => simp [solveDynamic,ha,combineAnswers,h0] at h
      | some x =>
        cases h1 : solveDynamic n c with
        | none => simp [solveDynamic,ha,combineAnswers,h0,h1] at h
        | some y =>
          simp [solveDynamic,ha,combineAnswers,h0,h1] at h
          subst b
          rw [Bool.and_eq_true,ih _ _ h0,ih _ _ h1]
          exact hv.symm
    | branch x =>
      cases h0 : solveDynamic n (simplify (restrict x false e)) with
      | none => simp [solveDynamic,ha,combineBranches,h0] at h
      | some a =>
        cases h1 : solveDynamic n (simplify (restrict x true e)) with
        | none => simp [solveDynamic,ha,combineBranches,h0,h1] at h
        | some c =>
          simp [solveDynamic,ha,combineBranches,h0,h1] at h
          subst b
          rw [Bool.or_eq_true,ih _ _ h0,ih _ _ h1,
            simplify_sat_iff,simplify_sat_iff]
          exact (restriction_sat_split x e).symm

-- Executable regression on the former linked-family obstruction.
example : solveDynamic 16 (linkedFamily 3) = some true := by decide

#print axioms smart_and_correct
#print axioms smart_or_correct
#print axioms simplify_correct
#print axioms simplify_sat_iff
#print axioms select_action_valid
#print axioms dynamic_sound

/- Completeness via a strictly decreasing syntactic potential.
   This bounds depth, not the number of visited states. -/
def potential : Expr → Nat
  | .bot | .top => 1
  | .lit _ _ => 2
  | .conj a b | .disj a b => potential a + potential b + 1

theorem potential_positive (e : Expr) : 0 < potential e := by
  cases e <;> simp [potential] <;> omega

theorem restriction_potential (x : Nat) (b : Bool) (e : Expr) :
    potential (restrict x b e) ≤ potential e := by
  induction e with
  | bot => exact Nat.le_refl _
  | top => exact Nat.le_refl _
  | lit y p =>
    by_cases h : y = x
    · cases p <;> cases b <;> simp [restrict,h,constantExpr,potential]
    · simp [restrict,h,potential]
  | conj a c ia ic =>
    simp only [restrict,potential]
    omega
  | disj a c ia ic =>
    simp only [restrict,potential]
    omega

theorem restriction_strict (x : Nat) (b : Bool) (e : Expr)
    (h : x ∈ vars e) : potential (restrict x b e) < potential e := by
  induction e with
  | bot => simp [vars] at h
  | top => simp [vars] at h
  | lit y p =>
    have he : x = y := by simpa [vars] using h
    subst y
    cases p <;> cases b <;> simp [restrict,constantExpr,potential]
  | conj a c ia ic =>
    change x ∈ vars a ++ vars c at h
    simp only [restrict,potential]
    rcases List.mem_append.mp h with ha | hc
    · have h1 := ia ha
      have h2 := restriction_potential x b c
      omega
    · have h1 := restriction_potential x b a
      have h2 := ic hc
      omega
  | disj a c ia ic =>
    change x ∈ vars a ++ vars c at h
    simp only [restrict,potential]
    rcases List.mem_append.mp h with ha | hc
    · have h1 := ia ha
      have h2 := restriction_potential x b c
      omega
    · have h1 := restriction_potential x b a
      have h2 := ic hc
      omega

theorem smart_and_potential (a b : Expr) :
    potential (smartAnd a b) ≤ potential a + potential b + 1 := by
  cases a <;> cases b <;> simp [smartAnd,potential] <;> omega

theorem smart_or_potential (a b : Expr) :
    potential (smartOr a b) ≤ potential a + potential b + 1 := by
  cases a <;> cases b <;> simp [smartOr,potential] <;> omega

theorem simplify_potential (e : Expr) :
    potential (simplify e) ≤ potential e := by
  induction e with
  | bot => exact Nat.le_refl _
  | top => exact Nat.le_refl _
  | lit x p => exact Nat.le_refl _
  | conj a b ia ib =>
    have hh := smart_and_potential (simplify a) (simplify b)
    change potential (smartAnd (simplify a) (simplify b)) ≤ potential a + potential b + 1
    omega
  | disj a b ia ib =>
    have hh := smart_or_potential (simplify a) (simplify b)
    change potential (smartOr (simplify a) (simplify b)) ≤ potential a + potential b + 1
    omega

theorem empty_vars_check (e : Expr) (h : vars e = []) :
    checkDecomposable e = true := by
  induction e with
  | bot => rfl
  | top => rfl
  | lit x p => simp [vars] at h
  | conj a b ia ib =>
    change vars a ++ vars b = [] at h
    have hh : vars a = [] ∧ vars b = [] := by simpa using h
    simp [checkDecomposable,ia hh.1,ib hh.2,hh.1,disjointCheck]
  | disj a b ia ib =>
    change vars a ++ vars b = [] at h
    have hh : vars a = [] ∧ vars b = [] := by simpa using h
    simp [checkDecomposable,ia hh.1,ib hh.2]

def Action.Progress (e : Expr) : Action → Prop
  | .terminal _ => True
  | .split a b => potential a < potential e ∧ potential b < potential e
  | .branch x => x ∈ vars e
  | .stuck => False

private theorem branch_progress (e : Expr) (xs : List Nat)
    (he : xs = vars e) (hne : xs ≠ []) : (branchFrom xs).Progress e := by
  cases xs with
  | nil => exact False.elim (hne rfl)
  | cons x xs =>
    change x ∈ vars e
    rw [← he]
    exact List.Mem.head xs

private theorem fallback_progress (e : Expr) (h : vars e ≠ []) :
    (selectFallback e).Progress e := by
  cases e with
  | bot => exact False.elim (h rfl)
  | top => exact False.elim (h rfl)
  | lit x p =>
    change x ∈ vars (.lit x p)
    exact List.Mem.head []
  | disj a b =>
    exact branch_progress (.disj a b) _ rfl h
  | conj a b =>
    change (if disjointCheck (vars a) (vars b) = true then Action.split a b
      else branchFrom (vars (.conj a b))).Progress (.conj a b)
    by_cases hd : disjointCheck (vars a) (vars b) = true
    · rw [if_pos hd]
      change potential a < potential a + potential b + 1 ∧
        potential b < potential a + potential b + 1
      omega
    · rw [if_neg hd]
      exact branch_progress _ _ rfl h

theorem action_progress (e : Expr) : (selectAction e).Progress e := by
  unfold selectAction
  by_cases h : checkDecomposable e = true
  · rw [if_pos h]
    exact True.intro
  · rw [if_neg h]
    exact fallback_progress e (fun he => h (empty_vars_check e he))

theorem dynamic_complete (n : Nat) (e : Expr) (h : potential e ≤ n) :
    ∃ b, solveDynamic n e = some b := by
  induction n generalizing e with
  | zero =>
    have hp := potential_positive e
    omega
  | succ n ih =>
    have hp := action_progress e
    cases ha : selectAction e with
    | terminal b => exact ⟨b,by simp [solveDynamic,ha]⟩
    | stuck =>
      rw [ha] at hp
      exact False.elim hp
    | split a b =>
      rw [ha] at hp
      change potential a < potential e ∧ potential b < potential e at hp
      obtain ⟨x,hx⟩ := ih a (by omega)
      obtain ⟨y,hy⟩ := ih b (by omega)
      exact ⟨x && y,by simp [solveDynamic,ha,combineAnswers,hx,hy]⟩
    | branch x =>
      rw [ha] at hp
      change x ∈ vars e at hp
      have h0 := restriction_strict x false e hp
      have h1 := restriction_strict x true e hp
      have s0 := simplify_potential (restrict x false e)
      have s1 := simplify_potential (restrict x true e)
      obtain ⟨a,ha0⟩ := ih (simplify (restrict x false e)) (by omega)
      obtain ⟨b,ha1⟩ := ih (simplify (restrict x true e)) (by omega)
      exact ⟨a || b,by simp [solveDynamic,ha,combineBranches,ha0,ha1]⟩

def solveTotal (e : Expr) : Bool := (solveDynamic (potential e) e).getD false

theorem total_correct (e : Expr) : solveTotal e = true ↔ Sat e := by
  obtain ⟨b,hb⟩ := dynamic_complete (potential e) e (Nat.le_refl _)
  have hc := dynamic_sound (potential e) e b hb
  simpa [solveTotal,hb] using hc

theorem potential_node_bound (e : Expr) : potential e ≤ 2 * nodes e := by
  induction e with
  | bot => decide
  | top => decide
  | lit x p => exact Nat.le_refl 2
  | conj a b ia ib => simp only [potential,nodes]; omega
  | disj a b ia ib => simp only [potential,nodes]; omega

#print axioms potential_positive
#print axioms restriction_potential
#print axioms restriction_strict
#print axioms smart_and_potential
#print axioms smart_or_potential
#print axioms simplify_potential
#print axioms empty_vars_check
#print axioms action_progress
#print axioms dynamic_complete
#print axioms total_correct
#print axioms potential_node_bound

/- Exact full-recursion cost model, plus a CNF obstruction for the current
first-occurrence branching and constant-only simplification strategy. -/
def countedDynamic : Nat → Expr → Nat × Option Bool
  | 0, e => (1, solveDynamic 0 e)
  | n+1, e =>
    match selectAction e with
    | .terminal b => (1, some b)
    | .stuck => (1, none)
    | .split a b =>
      let l := countedDynamic n a
      let r := countedDynamic n b
      (1 + l.1 + r.1, combineAnswers l.2 r.2)
    | .branch x =>
      let l := countedDynamic n (simplify (restrict x false e))
      let r := countedDynamic n (simplify (restrict x true e))
      (1 + l.1 + r.1, combineBranches l.2 r.2)

theorem counted_dynamic_correct (n : Nat) (e : Expr) :
    (countedDynamic n e).2 = solveDynamic n e := by
  induction n generalizing e with
  | zero => rfl
  | succ n ih =>
    cases h : selectAction e <;> simp [countedDynamic,solveDynamic,h,ih]

theorem counted_upper (n : Nat) (e : Expr) :
    (countedDynamic n e).1 + 1 ≤ 2^(n+1) := by
  induction n generalizing e with
  | zero => exact Nat.le_refl _
  | succ n ih =>
    cases h : selectAction e with
    | terminal b =>
      simp only [countedDynamic,h]
      have hp := ih Expr.bot
      rw [Nat.pow_succ]
      omega
    | stuck =>
      simp only [countedDynamic,h]
      have hp := ih Expr.bot
      rw [Nat.pow_succ]
      omega
    | split a b =>
      simp only [countedDynamic,h]
      have ha := ih a
      have hb := ih b
      rw [Nat.pow_succ]
      omega
    | branch x =>
      simp only [countedDynamic,h]
      have ha := ih (simplify (restrict x false e))
      have hb := ih (simplify (restrict x true e))
      rw [Nat.pow_succ]
      omega

-- All clauses contain variable zero, so the top-level conjunction cannot
-- be split. Each extra clause is a tautology the current simplifier misses.
def paddedClause (i : Nat) : Expr :=
  .disj (.lit (i+1) true) (.disj (.lit (i+1) false) (.lit 0 true))

def paddedFamily : Nat → Expr
  | 0 => .lit 0 true
  | n+1 => .conj (paddedClause n) (paddedFamily n)

theorem padded_size (n : Nat) : nodes (paddedFamily n) = 6*n+1 := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp [paddedFamily,paddedClause,nodes,ih]
    omega

theorem padded_zero_mem (n : Nat) : 0 ∈ vars (paddedFamily n) := by
  induction n with
  | zero => simp [paddedFamily,vars]
  | succ n ih => simp [paddedFamily,paddedClause,vars]

theorem padded_vars_le (n y : Nat) (h : y ∈ vars (paddedFamily n)) :
    y ≤ n := by
  induction n with
  | zero =>
    have he : y = 0 := by simpa [paddedFamily,vars] using h
    omega
  | succ n ih =>
    change y ∈ vars (paddedClause n) ++ vars (paddedFamily n) at h
    rcases List.mem_append.mp h with hl | hr
    · simp [paddedClause,vars] at hl
      rcases hl with he | he | he <;> omega
    · have hh := ih hr
      omega

theorem restrict_absent (x : Nat) (b : Bool) (e : Expr)
    (h : x ∉ vars e) : restrict x b e = e := by
  induction e with
  | bot => rfl
  | top => rfl
  | lit y p =>
    have hn : y ≠ x := by
      intro he
      subst y
      exact h (by simp [vars])
    simp [restrict,hn]
  | conj a c ia ic =>
    have ha : x ∉ vars a := fun hm => h (List.mem_append.mpr (Or.inl hm))
    have hc : x ∉ vars c := fun hm => h (List.mem_append.mpr (Or.inr hm))
    simp [restrict,ia ha,ic hc]
  | disj a c ia ic =>
    have ha : x ∉ vars a := fun hm => h (List.mem_append.mpr (Or.inl hm))
    have hc : x ∉ vars c := fun hm => h (List.mem_append.mpr (Or.inr hm))
    simp [restrict,ia ha,ic hc]

theorem padded_simplify (n : Nat) : simplify (paddedFamily n) = paddedFamily n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    change smartAnd (simplify (paddedClause n)) (simplify (paddedFamily n)) =
      .conj (paddedClause n) (paddedFamily n)
    rw [ih]
    cases n <;> rfl

theorem padded_overlap (n : Nat) :
    disjointCheck (vars (paddedClause n)) (vars (paddedFamily n)) = false := by
  cases h : disjointCheck (vars (paddedClause n)) (vars (paddedFamily n)) with
  | false => rfl
  | true =>
    exfalso
    exact (disjoint_correct _ _).mp h 0 (by simp [paddedClause,vars]) (padded_zero_mem n)

theorem padded_action (n : Nat) :
    selectAction (paddedFamily (n+1)) = .branch (n+1) := by
  have hc : checkDecomposable (paddedFamily (n+1)) = false := by
    simp [paddedFamily,checkDecomposable,padded_overlap]
  unfold selectAction
  simp only [hc, Bool.false_eq_true, if_false]
  change (if disjointCheck (vars (paddedClause n)) (vars (paddedFamily n)) = true then
    Action.split (paddedClause n) (paddedFamily n)
    else branchFrom (vars (.conj (paddedClause n) (paddedFamily n)))) = .branch (n+1)
  simp only [padded_overlap, Bool.false_eq_true, if_false]
  rfl

theorem padded_branch (n : Nat) (b : Bool) :
    simplify (restrict (n+1) b (paddedFamily (n+1))) = paddedFamily n := by
  have hn : n+1 ∉ vars (paddedFamily n) := by
    intro hm
    have hh := padded_vars_le n (n+1) hm
    omega
  have h0 : 0 ≠ n+1 := by omega
  have hh : simplify (restrict (n+1) b (paddedClause n)) = .top := by
    cases b <;> simp [paddedClause,restrict,constantExpr,simplify,smartOr,h0]
  change smartAnd (simplify (restrict (n+1) b (paddedClause n)))
    (simplify (restrict (n+1) b (paddedFamily n))) = paddedFamily n
  rw [hh,restrict_absent _ _ _ hn,padded_simplify]
  cases n <;> rfl

theorem padded_exact_calls (n fuel : Nat) (h : n ≤ fuel) :
    (countedDynamic fuel (paddedFamily n)).1 + 1 = 2^(n+1) := by
  induction n generalizing fuel with
  | zero =>
    cases fuel <;> rfl
  | succ n ih =>
    cases fuel with
    | zero => omega
    | succ k =>
      have hk : n ≤ k := by omega
      have hc := ih k hk
      simp only [countedDynamic,padded_action,padded_branch]
      rw [Nat.pow_succ]
      omega

theorem padded_total_calls (n : Nat) :
    (countedDynamic (potential (paddedFamily n)) (paddedFamily n)).1 + 1 = 2^(n+1) := by
  apply padded_exact_calls
  induction n with
  | zero => decide
  | succ n ih =>
    simp only [paddedFamily,paddedClause,potential]
    omega

#print axioms counted_dynamic_correct
#print axioms counted_upper
#print axioms padded_size
#print axioms padded_zero_mem
#print axioms padded_vars_le
#print axioms restrict_absent
#print axioms padded_simplify
#print axioms padded_overlap
#print axioms padded_action
#print axioms padded_branch
#print axioms padded_exact_calls
#print axioms padded_total_calls

/- Identical-branch elimination: compare full residual syntax, not hashes.
   This counts recursive state visits, not the cost of equality checks. -/
theorem combine_same (a : Option Bool) : combineBranches a a = a := by
  cases a with
  | none => rfl
  | some b => cases b <;> rfl

def countedMerged : Nat → Expr → Nat × Option Bool
  | 0, e => (1, solveDynamic 0 e)
  | n+1, e =>
    match selectAction e with
    | .terminal b => (1, some b)
    | .stuck => (1, none)
    | .split a b =>
      let l := countedMerged n a
      let r := countedMerged n b
      (1 + l.1 + r.1, combineAnswers l.2 r.2)
    | .branch x =>
      let a := simplify (restrict x false e)
      let b := simplify (restrict x true e)
      if a = b then
        let l := countedMerged n a
        (1 + l.1, l.2)
      else
        let l := countedMerged n a
        let r := countedMerged n b
        (1 + l.1 + r.1, combineBranches l.2 r.2)

theorem merged_correct (n : Nat) (e : Expr) :
    (countedMerged n e).2 = solveDynamic n e := by
  induction n generalizing e with
  | zero => rfl
  | succ n ih =>
    cases h : selectAction e with
    | terminal b => simp [countedMerged,solveDynamic,h]
    | stuck => simp [countedMerged,solveDynamic,h]
    | split a b => simp [countedMerged,solveDynamic,h,ih]
    | branch x =>
      simp only [countedMerged,solveDynamic,h]
      split
      · rename_i he
        rw [← he,combine_same,ih]
      · simp only [ih]

def solveMerged (e : Expr) : Bool := ((countedMerged (potential e) e).2).getD false

theorem merged_total_correct (e : Expr) : solveMerged e = true ↔ Sat e := by
  unfold solveMerged
  rw [merged_correct]
  exact total_correct e

theorem merged_padded_calls (n fuel : Nat) (h : n ≤ fuel) :
    (countedMerged fuel (paddedFamily n)).1 = n+1 := by
  induction n generalizing fuel with
  | zero => cases fuel <;> rfl
  | succ n ih =>
    cases fuel with
    | zero => omega
    | succ k =>
      have hk : n ≤ k := by omega
      have hh := ih k hk
      simp only [countedMerged,padded_action,padded_branch,if_pos rfl,if_true]
      omega

/- Certified tautology elimination: collect literal disjuncts only.
   Conjunctive subtrees are ignored by this test, so no false positives
   arise from finding complementary literals inside conjunctions. -/
def orLits : Expr → List (Nat × Bool)
  | .lit x p => [(x,p)]
  | .disj a b => orLits a ++ orLits b
  | _ => []

theorem or_lit_true (v : Valuation) (e : Expr) (x : Nat) (p : Bool)
    (h : (x,p) ∈ orLits e) (hv : v x = p) : eval v e = true := by
  induction e with
  | bot => cases h
  | top => cases h
  | conj a b ia ib => cases h
  | lit y q =>
    have he : (x,p) = (y,q) := by simpa [orLits] using h
    injection he with hx hp
    subst y
    subst q
    cases p <;> simp [eval,hv]
  | disj a b ia ib =>
    change (x,p) ∈ orLits a ++ orLits b at h
    rcases List.mem_append.mp h with ha | hb
    · simp [eval,ia ha]
    · simp [eval,ib hb]

def complementCheck : List (Nat × Bool) → Bool
  | [] => false
  | (x,p) :: ls =>
    if (x,!p) ∈ ls then true else complementCheck ls

theorem complement_witness (ls : List (Nat × Bool))
    (h : complementCheck ls = true) :
    ∃ x p, (x,p) ∈ ls ∧ (x,!p) ∈ ls := by
  induction ls with
  | nil => cases h
  | cons l ls ih =>
    obtain ⟨x,p⟩ := l
    by_cases hm : (x,!p) ∈ ls
    · exact ⟨x,p,List.Mem.head _,List.Mem.tail _ hm⟩
    · have ht : complementCheck ls = true := by simpa [complementCheck,hm] using h
      obtain ⟨y,q,hy,hq⟩ := ih ht
      exact ⟨y,q,List.Mem.tail _ hy,List.Mem.tail _ hq⟩

def tautCheck (e : Expr) : Bool := complementCheck (orLits e)

theorem taut_check_sound (v : Valuation) (e : Expr)
    (h : tautCheck e = true) : eval v e = true := by
  obtain ⟨x,p,hp,hn⟩ := complement_witness (orLits e) h
  cases he : v x <;> cases p
  · exact or_lit_true v e x false hp he
  · exact or_lit_true v e x false hn he
  · exact or_lit_true v e x true hn he
  · exact or_lit_true v e x true hp he

def dropTautologies : Expr → Expr
  | .conj a b => smartAnd (dropTautologies a) (dropTautologies b)
  | .disj a b => if tautCheck (.disj a b) then .top else .disj a b
  | e => e

theorem drop_tautologies_correct (v : Valuation) (e : Expr) :
    eval v (dropTautologies e) = eval v e := by
  induction e with
  | bot => rfl
  | top => rfl
  | lit x p => rfl
  | conj a b ia ib => simp [dropTautologies,smart_and_correct,ia,ib,eval]
  | disj a b ia ib =>
    change eval v (if tautCheck (.disj a b) = true then .top else .disj a b) =
      eval v (.disj a b)
    by_cases h : tautCheck (.disj a b) = true
    · rw [if_pos h]
      exact (taut_check_sound v (.disj a b) h).symm
    · rw [if_neg h]

theorem drop_tautologies_sat (e : Expr) : Sat (dropTautologies e) ↔ Sat e := by
  constructor
  · intro ⟨v,h⟩
    exact ⟨v,(drop_tautologies_correct v e).symm.trans h⟩
  · intro ⟨v,h⟩
    exact ⟨v,(drop_tautologies_correct v e).trans h⟩

theorem padded_taut_check (n : Nat) : tautCheck (paddedClause n) = true := by
  simp [paddedClause,tautCheck,orLits,complementCheck]

theorem padded_preprocess (n : Nat) : dropTautologies (paddedFamily n) = .lit 0 true := by
  induction n with
  | zero => rfl
  | succ n ih =>
    change smartAnd (dropTautologies (paddedClause n)) (dropTautologies (paddedFamily n)) = .lit 0 true
    have hh : dropTautologies (paddedClause n) = .top := by
      change (if tautCheck (paddedClause n) = true then Expr.top else paddedClause n) = .top
      rw [if_pos (padded_taut_check n)]
    rw [hh,ih]
    rfl

def solvePreprocessed (e : Expr) : Bool := solveMerged (dropTautologies e)

theorem preprocessed_correct (e : Expr) : solvePreprocessed e = true ↔ Sat e :=
  (merged_total_correct (dropTautologies e)).trans (drop_tautologies_sat e)

theorem preprocessed_padded_calls (n : Nat) :
    (countedMerged (potential (dropTautologies (paddedFamily n)))
      (dropTautologies (paddedFamily n))).1 = 1 := by
  rw [padded_preprocess]
  rfl

#print axioms combine_same
#print axioms merged_correct
#print axioms merged_total_correct
#print axioms merged_padded_calls
#print axioms or_lit_true
#print axioms complement_witness
#print axioms taut_check_sound
#print axioms drop_tautologies_correct
#print axioms drop_tautologies_sat
#print axioms padded_taut_check
#print axioms padded_preprocess
#print axioms preprocessed_correct
#print axioms preprocessed_padded_calls

/- Regression family with no complementary literals within any clause.
   These finite checks do not establish an asymptotic lower bound. -/
def nonTautGadget (i : Nat) : Expr :=
  .conj (.disj (.lit (3*i+1) true) (.disj (.lit (3*i+2) true) (.lit 0 true)))
        (.disj (.lit (3*i+1) false) (.disj (.lit (3*i+3) true) (.lit 0 true)))

def nonTautFamily : Nat → Expr
  | 0 => .lit 0 true
  | n+1 => .conj (nonTautGadget n) (nonTautFamily n)

theorem non_taut_family_sat (n : Nat) : Sat (nonTautFamily n) := by
  refine ⟨fun _ => true, ?_⟩
  induction n with
  | zero => rfl
  | succ n ih => simp [nonTautFamily,nonTautGadget,eval,ih]

def preprocessedCalls (e : Expr) : Nat :=
  let f := dropTautologies e
  (countedMerged (potential f) f).1

-- Closed executable checks, not a proof of a universal growth recurrence.
example : preprocessedCalls (nonTautFamily 1) = 11 := by decide
example : preprocessedCalls (nonTautFamily 2) = 31 := by decide
set_option maxRecDepth 8192 in
set_option maxHeartbeats 2000000 in
example : preprocessedCalls (nonTautFamily 3) = 71 := by decide

#print axioms non_taut_family_sat

/- Certified unit propagation for conjunctive literal occurrences.
A literal inside a disjunction is never treated as a forced assignment. -/
def findUnit : Expr → Option (Nat × Bool)
  | .lit x p => some (x,p)
  | .conj a b => match findUnit a with
    | some u => some u
    | none => findUnit b
  | _ => none

theorem unit_forced (e : Expr) (x : Nat) (p : Bool)
    (hu : findUnit e = some (x,p)) (v : Valuation) (hv : eval v e = true) :
    v x = p := by
  induction e with
  | bot => cases hu
  | top => cases hu
  | disj a b ia ib => cases hu
  | lit y q =>
    simp [findUnit] at hu
    obtain ⟨hy,hq⟩ := hu
    subst y
    subst q
    cases p <;> simpa [eval] using hv
  | conj a b ia ib =>
    change (eval v a && eval v b) = true at hv
    rw [Bool.and_eq_true] at hv
    cases h : findUnit a with
    | none =>
      have hh : findUnit b = some (x,p) := by simpa [findUnit,h] using hu
      exact ib hh hv.2
    | some u =>
      have hh : findUnit a = some (x,p) := by simpa [findUnit,h] using hu
      exact ia hh hv.1

theorem unit_occurs (e : Expr) (x : Nat) (p : Bool)
    (hu : findUnit e = some (x,p)) : x ∈ vars e := by
  induction e with
  | bot => cases hu
  | top => cases hu
  | disj a b ia ib => cases hu
  | lit y q =>
    simp [findUnit] at hu
    obtain ⟨hy,hq⟩ := hu
    subst y
    simp [vars]
  | conj a b ia ib =>
    cases h : findUnit a with
    | none =>
      have hh : findUnit b = some (x,p) := by simpa [findUnit,h] using hu
      exact List.mem_append.mpr (Or.inr (ib hh))
    | some u =>
      have hh : findUnit a = some (x,p) := by simpa [findUnit,h] using hu
      exact List.mem_append.mpr (Or.inl (ia hh))

theorem unit_restrict_sat (e : Expr) (x : Nat) (p : Bool)
    (hu : findUnit e = some (x,p)) : Sat (restrict x p e) ↔ Sat e := by
  constructor
  · intro ⟨v,hv⟩
    exact ⟨assign v x p,(restriction_correct x p v e).symm.trans hv⟩
  · intro ⟨v,hv⟩
    have hp := unit_forced e x p hu v hv
    have he : assign v x p = v := by
      funext y
      by_cases hy : y = x
      · subst y; simp [assign,hp]
      · simp [assign,hy]
    exact ⟨v,by rw [restriction_correct,he,hv]⟩

def propagate : Nat → Expr → Expr
  | 0,e => e
  | n+1,e =>
    match findUnit e with
    | none => e
    | some (x,p) => propagate n (simplify (restrict x p e))

theorem propagate_sat (n : Nat) (e : Expr) : Sat (propagate n e) ↔ Sat e := by
  induction n generalizing e with
  | zero => rfl
  | succ n ih =>
    cases h : findUnit e with
    | none => simp [propagate,h]
    | some u =>
      obtain ⟨x,p⟩ := u
      simp only [propagate,h]
      exact (ih _).trans ((simplify_sat_iff _).trans (unit_restrict_sat e x p h))

theorem propagation_exhausted (n : Nat) (e : Expr) (h : potential e ≤ n) :
    findUnit (propagate n e) = none := by
  induction n generalizing e with
  | zero =>
    have hp := potential_positive e
    omega
  | succ n ih =>
    cases hu : findUnit e with
    | none => simp [propagate,hu]
    | some u =>
      obtain ⟨x,p⟩ := u
      have hp := restriction_strict x p e (unit_occurs e x p hu)
      have hs := simplify_potential (restrict x p e)
      simp only [propagate,hu]
      exact ih _ (by omega)

def unitPreprocess (e : Expr) : Expr :=
  let f := dropTautologies e
  propagate (potential f) f

def solveUnit (e : Expr) : Bool := solveMerged (unitPreprocess e)

theorem unit_solver_correct (e : Expr) : solveUnit e = true ↔ Sat e :=
  (merged_total_correct _).trans ((propagate_sat _ _).trans (drop_tautologies_sat e))

-- Show the prior non-tautological family collapses after a single forced unit.
theorem non_taut_find_unit (n : Nat) : findUnit (nonTautFamily n) = some (0,true) := by
  induction n with
  | zero => rfl
  | succ n ih => simpa [nonTautFamily,nonTautGadget,findUnit] using ih

theorem non_taut_drop (n : Nat) : dropTautologies (nonTautFamily n) = nonTautFamily n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    have h1 : 3*n+1 ≠ 3*n+2 := by omega
    have h2 : 3*n+1 ≠ 3*n+3 := by omega
    have h3 : 3*n+1 ≠ 0 := by omega
    have h4 : 3*n+2 ≠ 0 := by omega
    have h5 : 3*n+3 ≠ 0 := by omega
    simp only [nonTautFamily,dropTautologies,ih]
    have hg : dropTautologies (nonTautGadget n) = nonTautGadget n := by
      simp [nonTautGadget,dropTautologies,tautCheck,orLits,complementCheck,smartAnd,h1,h2,h3,h4,h5]
    rw [hg]
    cases n <;> rfl

theorem non_taut_unit_collapse (n : Nat) :
    simplify (restrict 0 true (nonTautFamily n)) = .top := by
  induction n with
  | zero => rfl
  | succ n ih =>
    have h1 : 3*n+1 ≠ 0 := by omega
    have h2 : 3*n+2 ≠ 0 := by omega
    have h3 : 3*n+3 ≠ 0 := by omega
    change smartAnd (simplify (restrict 0 true (nonTautGadget n)))
      (simplify (restrict 0 true (nonTautFamily n))) = .top
    rw [ih]
    simp [nonTautGadget,restrict,constantExpr,simplify,smartAnd,smartOr,h1,h2,h3]

theorem propagate_top (n : Nat) : propagate n .top = .top := by
  cases n <;> rfl

theorem non_taut_preprocess_top (n : Nat) : unitPreprocess (nonTautFamily n) = .top := by
  unfold unitPreprocess
  rw [non_taut_drop]
  change propagate (potential (nonTautFamily n)) (nonTautFamily n) = .top
  have hp := potential_positive (nonTautFamily n)
  cases h : potential (nonTautFamily n) with
  | zero => omega
  | succ k =>
    simp only [propagate,non_taut_find_unit,non_taut_unit_collapse]
    exact propagate_top k

theorem non_taut_unit_calls (n : Nat) :
    (countedMerged (potential (unitPreprocess (nonTautFamily n)))
      (unitPreprocess (nonTautFamily n))).1 = 1 := by
  rw [non_taut_preprocess_top]
  rfl

#print axioms unit_forced
#print axioms unit_occurs
#print axioms unit_restrict_sat
#print axioms propagate_sat
#print axioms propagation_exhausted
#print axioms unit_solver_correct
#print axioms non_taut_find_unit
#print axioms non_taut_drop
#print axioms non_taut_unit_collapse
#print axioms propagate_top
#print axioms non_taut_preprocess_top
#print axioms non_taut_unit_calls

/- Global memoization across recursive siblings. The key includes fuel,
   so even an inconclusive answer is cached with its exact semantics.
   Association-list lookup uses full structural equality, not a hash. -/
abbrev MemoKey := Nat × Expr
abbrev Memo := List (MemoKey × Option Bool)
abbrev MemoResult := Option Bool × Memo

def memoLookup (key : MemoKey) : Memo → Option (Option Bool)
  | [] => none
  | (k,r) :: tail => if key = k then some r else memoLookup key tail

def MemoValid (m : Memo) : Prop :=
  ∀ k r, (k,r) ∈ m → r = solveDynamic k.1 k.2

theorem memo_lookup_member (k : MemoKey) (m : Memo) (r : Option Bool)
    (h : memoLookup k m = some r) : (k,r) ∈ m := by
  induction m with
  | nil => cases h
  | cons entry tail ih =>
    obtain ⟨j,s⟩ := entry
    by_cases he : k = j
    · subst j
      simp [memoLookup] at h
      subst s
      exact List.Mem.head _
    · have ht : memoLookup k tail = some r := by simpa [memoLookup,he] using h
      exact List.Mem.tail _ (ih ht)

theorem memo_insert_valid (k : MemoKey) (r : Option Bool) (m : Memo)
    (hv : MemoValid m) (hr : r = solveDynamic k.1 k.2) :
    MemoValid ((k,r)::m) := by
  intro j s h
  rcases List.mem_cons.mp h with he | ht
  · cases he
    exact hr
  · exact hv j s ht

def memoWrap (k : MemoKey) (m : Memo) (compute : Unit → MemoResult) : MemoResult :=
  match memoLookup k m with
  | some r => (r,m)
  | none =>
    let out := compute ()
    (out.1, (k,out.1)::out.2)

theorem memo_wrap_correct (k : MemoKey) (m : Memo) (compute : Unit → MemoResult)
    (hv : MemoValid m)
    (hc : (compute ()).1 = solveDynamic k.1 k.2 ∧ MemoValid (compute ()).2) :
    (memoWrap k m compute).1 = solveDynamic k.1 k.2 ∧
      MemoValid (memoWrap k m compute).2 := by
  cases h : memoLookup k m with
  | none =>
    simp only [memoWrap,h]
    exact ⟨hc.1,memo_insert_valid _ _ _ hc.2 hc.1⟩
  | some r =>
    simp only [memoWrap,h]
    exact ⟨hv k r (memo_lookup_member k m r h),hv⟩

def memoStep (rec : Expr → Memo → MemoResult) (e : Expr) (m : Memo) : MemoResult :=
  match selectAction e with
  | .terminal b => (some b,m)
  | .stuck => (none,m)
  | .split a b =>
    let l := rec a m
    let r := rec b l.2
    (combineAnswers l.1 r.1,r.2)
  | .branch x =>
    let l := rec (simplify (restrict x false e)) m
    let r := rec (simplify (restrict x true e)) l.2
    (combineBranches l.1 r.1,r.2)

theorem memo_step_correct (n : Nat) (rec : Expr → Memo → MemoResult)
    (hrec : ∀ e m, MemoValid m →
      (rec e m).1 = solveDynamic n e ∧ MemoValid (rec e m).2)
    (e : Expr) (m : Memo) (hv : MemoValid m) :
    (memoStep rec e m).1 = solveDynamic (n+1) e ∧ MemoValid (memoStep rec e m).2 := by
  cases h : selectAction e with
  | terminal b => exact ⟨by simp [memoStep,solveDynamic,h],by simpa [memoStep,h] using hv⟩
  | stuck => exact ⟨by simp [memoStep,solveDynamic,h],by simpa [memoStep,h] using hv⟩
  | split a b =>
    have ha := hrec a m hv
    have hb := hrec b (rec a m).2 ha.2
    simp only [memoStep,solveDynamic,h]
    exact ⟨by rw [ha.1,hb.1],hb.2⟩
  | branch x =>
    have ha := hrec (simplify (restrict x false e)) m hv
    have hb := hrec (simplify (restrict x true e))
      (rec (simplify (restrict x false e)) m).2 ha.2
    simp only [memoStep,solveDynamic,h]
    exact ⟨by rw [ha.1,hb.1],hb.2⟩

def memoSolve : Nat → Expr → Memo → MemoResult
  | 0,e,m => memoWrap (0,e) m (fun _ => (solveDynamic 0 e,m))
  | n+1,e,m => memoWrap (n+1,e) m (fun _ => memoStep (memoSolve n) e m)

theorem memo_solver_invariant (n : Nat) (e : Expr) (m : Memo)
    (hv : MemoValid m) :
    (memoSolve n e m).1 = solveDynamic n e ∧ MemoValid (memoSolve n e m).2 := by
  induction n generalizing e m with
  | zero =>
    exact memo_wrap_correct (0,e) m _ hv ⟨rfl,hv⟩
  | succ n ih =>
    exact memo_wrap_correct (n+1,e) m _ hv
      (memo_step_correct n (memoSolve n) ih e m hv)

def solveMemo (e : Expr) : Bool :=
  let f := unitPreprocess e
  (memoSolve (potential f) f []).1.getD false

theorem memo_total_correct (e : Expr) : solveMemo e = true ↔ Sat e := by
  have hv : MemoValid [] := by intro k r h; cases h
  have he := (memo_solver_invariant (potential (unitPreprocess e)) (unitPreprocess e) [] hv).1
  change (memoSolve (potential (unitPreprocess e)) (unitPreprocess e) []).1.getD false = true ↔ Sat e
  rw [he]
  exact (total_correct _).trans ((propagate_sat _ _).trans (drop_tautologies_sat e))

-- On the older tautological family, without preprocessing, the two identical
-- children at equal fuel share one entry rather than recomputing both.
example : (memoSolve 8 (paddedFamily 3) []).2.length = 4 := by decide
example : solveMemo (nonTautFamily 3) = true := by decide
example : solveMemo (.conj (.lit 0 true) (.lit 0 false)) = false := by decide

#print axioms memo_lookup_member
#print axioms memo_insert_valid
#print axioms memo_wrap_correct
#print axioms memo_step_correct
#print axioms memo_solver_invariant
#print axioms memo_total_correct

end DecomposableSAT
