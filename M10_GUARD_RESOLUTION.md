# M10 — Guard resolution and Boolean arithmetization (2026-11-29)

This follows M9 in RESEARCH_MILESTONES.md. No claim of novelty, a general SAT upper bound, or P = NP is made.

## Model preservation

For literals a,b,g on distinct variables, set A = a OR b. The conjunction (A OR g) AND (A OR NOT g) is exactly A. If A is true both clauses hold; if false they demand opposite guard values. Equivalently the Boolean arithmetic expression (A+g-Ag)(A+1-g-A(1-g)) reduces to A on Boolean inputs. Adding the binary resolvent therefore preserves the entire model set, not just satisfiability. Each new binary has two original clauses as a checkable certificate.

For the M9 guarded odd-cycle family, each of the six original binary clauses appears with both guard polarities. All six are recovered; complementary pairs enforce inequalities on three variables. Traversing the odd parity cycle yields a contradiction without search. This argument applies to every positive k in that family. It does not cover all encodings or all 3-CNF.

## Cost

Let L count literal occurrences plus clauses, and m3 count eligible ternary clauses. The pass examines at most 3m3 constant-width signatures and adds at most 3m3 binary clauses. Expected O(L) time and O(L) storage in a word-RAM model with expected constant-time hashing of representable literal keys. Deterministic sorting of signatures instead gives O(L + m3 log(m3+1)) comparison operations for width-three input. Account separately for arbitrary-precision literal indexing, general-width normalization, and the existing solver's costs. The hybrid remains exponential in its unrestricted worst case unless a new bound is proved; this patch supplies no universal polynomial bound.

## Evidence

Run python -m unittest -v test_guard_resolution_sat. The three standalone test methods passed locally on the same preprocessing implementation, including 500 seeded formulas checked against every assignment of up to six variables and eight signed guard cases. The additional integration method targets the existing M9 family at k=1,2,5,20 with max_calls=1; its execution is pending repository CI. The implementation is a separate opt-in wrapper, leaving existing entry points unchanged.

## External context

OpenAI's November 23, 2026 VP/VNP preprint, superseded by November 24 results: https://github.com/openai/math/blob/main/preprints/VP-and-VNP-are-different-November-23-2026/README.md
Anthropic's claimed separation and formalization: https://github.com/anthropics/formal-math/tree/main/vp-vnp
Clay status: https://www.claymath.org/millennium/p-vs-np/

These proposed arithmetic-circuit lower bounds do not imply a separation of Boolean P and NP. The elementary guard identity is classical resolution, not an application or verification of either preprint.

## Next falsification gate

Construct equivalent parity encodings with no single opposite-guard pair, then measure residual search and certificate growth. Investigate bounded-width resolution and explicitly distinguish expected hash-table bounds from deterministic bounds.
