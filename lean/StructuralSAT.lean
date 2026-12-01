/-! Elementary Boolean lemmas for the structural SAT research. No Mathlib dependency. -/
set_option warningAsError true

namespace StructuralSAT

def guard (a g : Bool) : Bool :=
  (a || g) && (a || !g)

def opposite (a b : Bool) : Bool :=
  (a || b) && (!a || !b)

theorem guard_resolution (a g : Bool) : guard a g = a := by
  cases a <;> cases g <;> rfl

theorem binary_recovery (a b g : Bool) :
    guard (a || b) g = (a || b) :=
  guard_resolution (a || b) g

theorem model_preservation (a b g rest : Bool) :
    (guard (a || b) g && rest) = ((a || b) && rest) := by
  rw [binary_recovery]

theorem odd_cycle (a b c : Bool) :
    ((opposite a b && opposite b c) && opposite c a) = false := by
  cases a <;> cases b <;> cases c <;> rfl

theorem guarded_odd_cycle (a b c g1 g2 g3 g4 g5 g6 : Bool) :
    (((guard (a || b) g1 && guard (!a || !b) g2) &&
      (guard (b || c) g3 && guard (!b || !c) g4)) &&
      (guard (c || a) g5 && guard (!c || !a) g6)) = false := by
  simp only [guard_resolution]
  exact odd_cycle a b c

#print axioms guard_resolution
#print axioms binary_recovery
#print axioms model_preservation
#print axioms odd_cycle
#print axioms guarded_odd_cycle

end StructuralSAT
