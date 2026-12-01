/-! Davis–Putnam elimination for an already partitioned pivot-free CNF.
The pivot is represented by an independent Boolean, not a variable in the bodies. -/
set_option warningAsError true
namespace SymbolicElimination

abbrev Literal := Nat × Bool
abbrev Clause := List Literal
abbrev CNF := List Clause
abbrev Valuation := Nat → Bool

def evalLiteral (v : Valuation) (l : Literal) : Bool :=
  if l.2 then v l.1 else !(v l.1)

def evalClause (v : Valuation) : Clause → Bool
  | [] => false
  | l :: ls => evalLiteral v l || evalClause v ls

def evalCNF (v : Valuation) : CNF → Bool
  | [] => true
  | c :: cs => evalClause v c && evalCNF v cs

def resolveRow (p : Clause) : CNF → CNF
  | [] => []
  | q :: qs => (p ++ q) :: resolveRow p qs

def cross : CNF → CNF → CNF
  | [], _ => []
  | p :: ps, qs => resolveRow p qs ++ cross ps qs

def eliminate (r p q : CNF) : CNF := r ++ cross p q

-- p and q hold the bodies of positive and negative pivot clauses.
def pivotValue (r p q b : Bool) : Bool :=
  r && (b || p) && (!b || q)

def evalPivot (v : Valuation) (r p q : CNF) (b : Bool) : Bool :=
  pivotValue (evalCNF v r) (evalCNF v p) (evalCNF v q) b

theorem clause_append (v : Valuation) (a b : Clause) :
    evalClause v (a ++ b) = (evalClause v a || evalClause v b) := by
  induction a with
  | nil => rfl
  | cons l ls ih =>
    change (evalLiteral v l || evalClause v (ls ++ b)) =
      ((evalLiteral v l || evalClause v ls) || evalClause v b)
    rw [ih]
    cases evalLiteral v l <;> cases evalClause v ls <;> cases evalClause v b <;> rfl

theorem cnf_append (v : Valuation) (a b : CNF) :
    evalCNF v (a ++ b) = (evalCNF v a && evalCNF v b) := by
  induction a with
  | nil => rfl
  | cons c cs ih =>
    change (evalClause v c && evalCNF v (cs ++ b)) =
      ((evalClause v c && evalCNF v cs) && evalCNF v b)
    rw [ih]
    cases evalClause v c <;> cases evalCNF v cs <;> cases evalCNF v b <;> rfl

theorem row_correct (v : Valuation) (p : Clause) (qs : CNF) :
    evalCNF v (resolveRow p qs) = (evalClause v p || evalCNF v qs) := by
  induction qs with
  | nil =>
    cases evalClause v p <;> rfl
  | cons q qs ih =>
    change (evalClause v (p ++ q) && evalCNF v (resolveRow p qs)) =
      (evalClause v p || (evalClause v q && evalCNF v qs))
    rw [clause_append, ih]
    cases evalClause v p <;> cases evalClause v q <;> cases evalCNF v qs <;> rfl

theorem cross_correct (v : Valuation) (ps qs : CNF) :
    evalCNF v (cross ps qs) = (evalCNF v ps || evalCNF v qs) := by
  induction ps with
  | nil => rfl
  | cons p ps ih =>
    change evalCNF v (resolveRow p qs ++ cross ps qs) =
      ((evalClause v p && evalCNF v ps) || evalCNF v qs)
    rw [cnf_append, row_correct, ih]
    cases evalClause v p <;> cases evalCNF v ps <;> cases evalCNF v qs <;> rfl

theorem pivot_identity (r p q : Bool) :
    (pivotValue r p q false || pivotValue r p q true) = (r && (p || q)) := by
  cases r <;> cases p <;> cases q <;> rfl

theorem elimination_correct (v : Valuation) (r p q : CNF) :
    evalCNF v (eliminate r p q) =
      (evalPivot v r p q false || evalPivot v r p q true) := by
  unfold eliminate evalPivot
  rw [cnf_append, cross_correct, pivot_identity]

theorem row_count (p : Clause) (qs : CNF) : (resolveRow p qs).length = qs.length := by
  induction qs with
  | nil => rfl
  | cons q qs ih =>
    change (resolveRow p qs).length + 1 = qs.length + 1
    rw [ih]

theorem cross_count (ps qs : CNF) : (cross ps qs).length = ps.length * qs.length := by
  induction ps with
  | nil => simp [cross]
  | cons p ps ih =>
    simp only [cross, List.length_append, List.length_cons, row_count, ih, Nat.add_mul, Nat.one_mul]
    exact Nat.add_comm _ _

theorem elimination_count (r p q : CNF) :
    (eliminate r p q).length = r.length + p.length * q.length := by
  unfold eliminate
  rw [List.length_append, cross_count]

#print axioms clause_append
#print axioms cnf_append
#print axioms row_correct
#print axioms cross_correct
#print axioms pivot_identity
#print axioms elimination_correct
#print axioms row_count
#print axioms cross_count
#print axioms elimination_count

end SymbolicElimination
