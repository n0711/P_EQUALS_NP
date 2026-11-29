/-! Exact CNF residuals, branching and syntactic frontier compression. -/
set_option warningAsError true
namespace ResidualSAT

abbrev Literal := Nat × Bool
abbrev Clause := List Literal
abbrev CNF := List Clause
abbrev Valuation := Nat → Bool

def assign (v : Valuation) (x : Nat) (b : Bool) : Valuation :=
  fun y => if y = x then b else v y

def evalLiteral (v : Valuation) (l : Literal) : Bool :=
  if l.2 then v l.1 else !(v l.1)

def evalClause (v : Valuation) : Clause → Bool
  | [] => false
  | l :: ls => evalLiteral v l || evalClause v ls

def evalCNF (v : Valuation) : CNF → Bool
  | [] => true
  | c :: cs => evalClause v c && evalCNF v cs

-- none denotes a satisfied clause; some [] denotes a contradiction.
def restrictClause (x : Nat) (b : Bool) : Clause → Option Clause
  | [] => some []
  | l :: ls =>
    if l.1 = x then
      if l.2 = b then none else restrictClause x b ls
    else
      (restrictClause x b ls).map (fun tail => l :: tail)

def evalResidual (v : Valuation) : Option Clause → Bool
  | none => true
  | some c => evalClause v c

def restrictCNF (x : Nat) (b : Bool) : CNF → CNF
  | [] => []
  | c :: cs =>
    match restrictClause x b c with
    | none => restrictCNF x b cs
    | some d => d :: restrictCNF x b cs

theorem restrict_clause_correct (v : Valuation) (x : Nat) (b : Bool) (c : Clause) :
    evalResidual v (restrictClause x b c) = evalClause (assign v x b) c := by
  induction c with
  | nil => rfl
  | cons l ls ih =>
    obtain ⟨y,s⟩ := l
    by_cases h : y = x
    · subst y
      cases s <;> cases b <;>
        simp [restrictClause, evalClause, evalLiteral, assign, evalResidual, ih] <;> exact ih
    · cases ht : restrictClause x b ls with
      | none =>
        rw [ht] at ih
        cases s <;> simp [restrictClause, evalClause, evalLiteral, assign, h, ht, evalResidual] at ih ⊢ <;>
          simp [← ih]
      | some d =>
        rw [ht] at ih
        cases s <;> simp [restrictClause, evalClause, evalLiteral, assign, h, ht, evalResidual] at ih ⊢ <;>
          rw [ih]

theorem restrict_cnf_correct (v : Valuation) (x : Nat) (b : Bool) (f : CNF) :
    evalCNF v (restrictCNF x b f) = evalCNF (assign v x b) f := by
  induction f with
  | nil => rfl
  | cons c cs ih =>
    have hc := restrict_clause_correct v x b c
    cases h : restrictClause x b c with
    | none =>
      rw [h] at hc
      change true = evalClause (assign v x b) c at hc
      simp [restrictCNF, h, evalCNF, ← hc, ih]
    | some d =>
      rw [h] at hc
      change evalClause v d = evalClause (assign v x b) c at hc
      simp [restrictCNF, h, evalCNF, hc, ih]

def Sat (f : CNF) : Prop := ∃ v : Valuation, evalCNF v f = true

theorem sat_split (f : CNF) (x : Nat) :
    Sat f ↔ Sat (restrictCNF x false f) ∨ Sat (restrictCNF x true f) := by
  constructor
  · intro ⟨v,hv⟩
    have he : assign v x (v x) = v := by
      funext y
      by_cases h : y = x
      · subst y; simp [assign]
      · simp [assign, h]
    have hr := restrict_cnf_correct v x (v x) f
    rw [he, hv] at hr
    cases h : v x with
    | false =>
      rw [h] at hr
      exact Or.inl ⟨v,hr⟩
    | true =>
      rw [h] at hr
      exact Or.inr ⟨v,hr⟩
  · intro h
    cases h with
    | inl hl =>
      obtain ⟨v,hv⟩ := hl
      exact ⟨assign v x false, (restrict_cnf_correct v x false f).symm.trans hv⟩
    | inr hr =>
      obtain ⟨v,hv⟩ := hr
      exact ⟨assign v x true, (restrict_cnf_correct v x true f).symm.trans hv⟩

def dedup : List CNF → List CNF
  | [] => []
  | f :: fs => if f ∈ fs then dedup fs else f :: dedup fs

theorem mem_dedup (f : CNF) (fs : List CNF) :
    f ∈ dedup fs ↔ f ∈ fs := by
  induction fs with
  | nil => rfl
  | cons g gs ih =>
    by_cases h : g ∈ gs
    · simp only [dedup, if_pos h, ih, List.mem_cons]
      constructor
      · exact Or.inr
      · intro hm
        cases hm with
        | inl he => subst f; exact h
        | inr ht => exact ht
    · simp [dedup, h, ih]

def FrontierSat (fs : List CNF) : Prop := ∃ f, f ∈ fs ∧ Sat f

theorem dedup_sat (fs : List CNF) : FrontierSat (dedup fs) ↔ FrontierSat fs := by
  constructor
  · intro ⟨f,hm,hs⟩
    exact ⟨f,(mem_dedup f fs).mp hm,hs⟩
  · intro ⟨f,hm,hs⟩
    exact ⟨f,(mem_dedup f fs).mpr hm,hs⟩

#print axioms restrict_clause_correct
#print axioms restrict_cnf_correct
#print axioms sat_split
#print axioms mem_dedup
#print axioms dedup_sat

-- Equality-pair counterfamily. Even indices are assigned first.
def pairFormula (start : Nat) : Nat → CNF
  | 0 => []
  | n+1 => [(start,false),(start+1,true)] ::
           [(start,true),(start+1,false)] :: pairFormula (start+2) n

def unitResidual (start : Nat) : List Bool → CNF
  | [] => []
  | b :: bs => [(start+1,b)] :: unitResidual (start+2) bs

def prefixRestrict (start : Nat) : List Bool → CNF → CNF
  | [], f => f
  | b :: bs, f => prefixRestrict (start+2) bs (restrictCNF start b f)

theorem pairFormula_length (start n : Nat) :
    (pairFormula start n).length = 2*n := by
  induction n generalizing start with
  | zero => rfl
  | succ n ih =>
    simp [pairFormula, ih]
    omega

private theorem pair_unchanged_below (x : Nat) (b : Bool) (n start : Nat)
    (h : x < start) : restrictCNF x b (pairFormula start n) = pairFormula start n := by
  induction n generalizing start with
  | zero => rfl
  | succ n ih =>
    have h1 : start ≠ x := by omega
    have h2 : start+1 ≠ x := by omega
    have ht := ih (start+2) (by omega)
    simp [pairFormula, restrictCNF, restrictClause, h1, h2, ht]

private theorem prefix_keeps_unit (bs : List Bool) (start y : Nat) (s : Bool)
    (f : CNF) (h : y < start) :
    prefixRestrict start bs ([(y,s)] :: f) =
      [(y,s)] :: prefixRestrict start bs f := by
  induction bs generalizing start f with
  | nil => rfl
  | cons b bs ih =>
    have hstep : restrictCNF start b ([(y,s)] :: f) =
        [(y,s)] :: restrictCNF start b f := by
      simp [restrictCNF, restrictClause, Nat.ne_of_lt h]
    simp only [prefixRestrict, hstep]
    exact ih (start+2) (restrictCNF start b f) (by omega)

theorem prefix_residual_exact (bs : List Bool) (start : Nat) :
    prefixRestrict start bs (pairFormula start bs.length) =
      unitResidual start bs := by
  induction bs generalizing start with
  | nil => rfl
  | cons b bs ih =>
    have ht := pair_unchanged_below start b bs.length (start+2) (by omega)
    have hne : start+1 ≠ start := by omega
    have hstep : restrictCNF start b (pairFormula start (bs.length+1)) =
        [(start+1,b)] :: pairFormula (start+2) bs.length := by
      cases b <;> simp [pairFormula, restrictCNF, restrictClause, hne, ht]
    change prefixRestrict (start+2) bs
      (restrictCNF start b (pairFormula start (bs.length+1))) =
        [(start+1,b)] :: unitResidual (start+2) bs
    rw [hstep, prefix_keeps_unit bs (start+2) (start+1) b _ (by omega), ih]

theorem unit_residual_injective (start : Nat) (a b : List Bool)
    (h : unitResidual start a = unitResidual start b) : a = b := by
  induction a generalizing start b with
  | nil =>
    cases b with
    | nil => rfl
    | cons c cs => simp [unitResidual] at h
  | cons c cs ih =>
    cases b with
    | nil => simp [unitResidual] at h
    | cons d ds =>
      change ([(start+1,c)] :: unitResidual (start+2) cs) =
        ([(start+1,d)] :: unitResidual (start+2) ds) at h
      injection h with hh ht
      have hb : c = d := by
        have hp := congrArg (fun cl : Clause => (cl.headD (0,false)).2) hh
        exact hp
      have htail := ih (start+2) ds ht
      rw [hb, htail]

theorem prefix_residual_injective (start : Nat) (n : Nat) (a b : List Bool)
    (ha : a.length = n) (hb : b.length = n)
    (h : prefixRestrict start a (pairFormula start n) =
      prefixRestrict start b (pairFormula start n)) : a = b := by
  have h1 := prefix_residual_exact a start
  have h2 := prefix_residual_exact b start
  rw [ha] at h1
  rw [hb] at h2
  exact unit_residual_injective start a b (h1.symm.trans (h.trans h2))

#print axioms pairFormula_length
#print axioms prefix_residual_exact
#print axioms unit_residual_injective
#print axioms prefix_residual_injective

/- Explicit obstruction to polynomial width from syntactic merging alone.
   The family consists of independent equality gadgets. -/

def equalityGadget (i : Nat) : CNF :=
  [[(2*i, false), (2*i+1, true)], [(2*i, true), (2*i+1, false)]]

def equalityFamily (i : Nat) : Nat → CNF
  | 0 => []
  | n+1 => equalityGadget i ++ equalityFamily (i+1) n

def unitResidual (i : Nat) : List Bool → CNF
  | [] => []
  | b :: bs => [(2*i+1,b)] :: unitResidual (i+1) bs

def restrictGuards (i : Nat) : List Bool → CNF → CNF
  | [], f => f
  | b :: bs, f => restrictGuards (i+1) bs (restrictCNF (2*i) b f)

theorem restrict_append (x : Nat) (b : Bool) (f g : CNF) :
    restrictCNF x b (f ++ g) = restrictCNF x b f ++ restrictCNF x b g := by
  induction f with
  | nil => rfl
  | cons c cs ih =>
    cases h : restrictClause x b c <;> simp [restrictCNF, h, ih]

theorem gadget_restrict (i : Nat) (b : Bool) :
    restrictCNF (2*i) b (equalityGadget i) = [[(2*i+1,b)]] := by
  have h : 2*i+1 ≠ 2*i := by omega
  cases b <;> simp [equalityGadget, restrictCNF, restrictClause, h]

theorem family_untouched (x i n : Nat) (b : Bool) (h : x < 2*i) :
    restrictCNF x b (equalityFamily i n) = equalityFamily i n := by
  induction n generalizing i with
  | zero => rfl
  | succ n ih =>
    have h1 : 2*i ≠ x := by omega
    have h2 : 2*i+1 ≠ x := by omega
    have h3 : x < 2*(i+1) := by omega
    rw [equalityFamily, restrict_append, ih (i+1) h3]
    simp [equalityGadget, restrictCNF, restrictClause, h1, h2]

theorem guard_restrict_append (i : Nat) (bs : List Bool) (f g : CNF) :
    restrictGuards i bs (f ++ g) = restrictGuards i bs f ++ restrictGuards i bs g := by
  induction bs generalizing i f g with
  | nil => rfl
  | cons b bs ih =>
    simp only [restrictGuards, restrict_append]
    exact ih (i+1) _ _

theorem unit_untouched (y i : Nat) (s : Bool) (bs : List Bool) (h : y < 2*i) :
    restrictGuards i bs [[(y,s)]] = [[(y,s)]] := by
  induction bs generalizing i with
  | nil => rfl
  | cons b bs ih =>
    have h1 : y ≠ 2*i := by omega
    have h2 : y < 2*(i+1) := by omega
    simp only [restrictGuards, restrictCNF, restrictClause, h1, if_false,
      Option.map_some]
    exact ih (i+1) h2

theorem family_residual (i : Nat) (bs : List Bool) :
    restrictGuards i bs (equalityFamily i bs.length) = unitResidual i bs := by
  induction bs generalizing i with
  | nil => rfl
  | cons b bs ih =>
    have h : 2*i < 2*(i+1) := by omega
    have h' : 2*i+1 < 2*(i+1) := by omega
    simp only [List.length_cons, equalityFamily, restrictGuards, restrict_append,
      gadget_restrict, family_untouched _ _ _ _ h]
    rw [guard_restrict_append, unit_untouched _ _ _ _ h', ih]
    rfl

theorem residual_injective (i : Nat) (a b : List Bool)
    (h : unitResidual i a = unitResidual i b) : a = b := by
  induction a generalizing i b with
  | nil =>
    cases b with
    | nil => rfl
    | cons b bs => simp [unitResidual] at h
  | cons a as ih =>
    cases b with
    | nil => simp [unitResidual] at h
    | cons b bs =>
      simp only [unitResidual, List.cons.injEq, Prod.mk.injEq, true_and] at h
      obtain ⟨hab, ht⟩ := h
      rw [hab, ih (i+1) bs ht]

def allBits : Nat → List (List Bool)
  | 0 => [[]]
  | n+1 => (allBits n).map (List.cons false) ++ (allBits n).map (List.cons true)

theorem all_bits_count (n : Nat) : (allBits n).length = 2^n := by
  induction n with
  | zero => rfl
  | succ n ih =>
    simp only [allBits, List.length_append, List.length_map, ih]
    exact (Nat.mul_two (2^n)).symm.trans (Nat.pow_succ 2 n).symm

theorem all_bits_length (n : Nat) (bs : List Bool) (h : bs ∈ allBits n) :
    bs.length = n := by
  induction n generalizing bs with
  | zero => simpa [allBits] using h
  | succ n ih =>
    simp only [allBits, List.mem_append, List.mem_map] at h
    rcases h with ⟨a, ha, he⟩ | ⟨a, ha, he⟩
    · subst bs
      simp [ih a ha]
    · subst bs
      simp [ih a ha]

theorem distinct_guard_paths (i n : Nat) (a b : List Bool)
    (ha : a.length = n) (hb : b.length = n)
    (h : restrictGuards i a (equalityFamily i n) =
      restrictGuards i b (equalityFamily i n)) : a = b := by
  -- Restore each path's own length before applying the residual identity.
  have h1 := family_residual i a
  have h2 := family_residual i b
  rw [ha] at h1
  rw [hb] at h2
  apply residual_injective i a b
  rw [← h1, ← h2]
  exact h

#print axioms gadget_restrict
#print axioms family_residual
#print axioms residual_injective
#print axioms all_bits_count
#print axioms all_bits_length
#print axioms distinct_guard_paths

end ResidualSAT
