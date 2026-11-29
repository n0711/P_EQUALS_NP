# M14: Lean 4 formal verification

This milestone intentionally precedes M11–M13. It formalizes elementary mathematical statements independently of the Python implementation and of the draft M10 branch. It does not assume the Riemann Hypothesis or any proposed VP/VNP result.

## Reproduce

Install Elan using the official Lean documentation. From this directory run:

    lean --version
    lean StructuralSAT.lean

The toolchain is pinned in lean-toolchain. No external Lean library is required. CI treats warnings as errors and checks the five printed axiom dependencies.

## Theorem scope

- guard_resolution: complementary guard clauses collapse to their common Boolean body.
- binary_recovery: the body can be a binary disjunction.
- model_preservation: replacement preserves truth under arbitrary Boolean remainder of the formula, hence pointwise for every assignment.
- odd_cycle: three pairwise opposite Boolean values are impossible.
- guarded_odd_cycle: the same contradiction survives independent complementary guards on all six binary clauses.

These are universal Boolean identities, not merely finite test observations. A successful Lean build checks the submitted proofs, but does not certify the Python solver, the completeness of preprocessing, its complexity, or P = NP.

## Evidence boundary

Local Lean execution unavailable in the authoring environment. The GitHub Actions workflow must finish successfully before these declarations are described as machine-checked. Record the run ID and source SHA in a subsequent evidence addendum.

## Next gate

Define CNF syntax, valuations, signed literal evaluation and a verified resolution step with explicit parent certificates. Then connect the concrete Python transformation to that specification; keep asymptotic complexity a separate proof obligation.
