import itertools
import random
import unittest

from guard_resolution_sat import recover_guarded_binaries


def evaluate(clauses, bits):
    return all(any(bits[abs(v)-1] == (v > 0) for v in c) for c in clauses)


class GuardResolutionTests(unittest.TestCase):
    def test_signed_guards(self):
        for a, b, g in itertools.product((-1, 1), (-2, 2), (-3, 3)):
            original = [(a, b, g), (-g, b, a)]
            augmented, proofs = recover_guarded_binaries(original)
            self.assertEqual(len(proofs), 1)
            self.assertEqual(set(next(iter(proofs))), {a, b})
            for bits in itertools.product((False, True), repeat=3):
                self.assertEqual(evaluate(original, bits), evaluate(augmented, bits))

    def test_random_model_equivalence(self):
        rng = random.Random(20261129)
        for _ in range(500):
            n = rng.randint(1, 6)
            lits = [s*v for v in range(1, n+1) for s in (-1, 1)]
            original = [tuple(rng.choice(lits) for _ in range(rng.randrange(5)))
                        for _ in range(rng.randrange(20))]
            augmented, proofs = recover_guarded_binaries(iter(original))
            for body, (p, q) in proofs.items():
                self.assertIn(p, original)
                self.assertIn(q, original)
                self.assertEqual(set(p) & set(q), set(body))
                self.assertEqual(set(p) - set(body), {-v for v in set(q) - set(body)})
            for bits in itertools.product((False, True), repeat=n):
                self.assertEqual(evaluate(original, bits), evaluate(augmented, bits))

    def test_no_tautological_or_duplicate_derivations(self):
        original = [(1, 2, 3), (1, 2, -3), (1, 2), (1, -1, 3),
                    (1, 1, -3)]
        self.assertEqual(recover_guarded_binaries(original), (original, {}))

    def test_guarded_m9_family_at_root(self):
        from guard_resolution_sat import guard_resolution_sat
        from test_structural_branch_lower_bound import branch_family

        for k in (1, 2, 5, 20):
            n, clauses = branch_family(k, odd_cycle=True)
            guarded = [c + (g,) for c in clauses if len(c) == 2
                       for g in (n + 1, -n - 1)]
            guarded.extend(c for c in clauses if len(c) == 3)
            model, stats = guard_resolution_sat(n + 1, guarded, max_calls=1)
            self.assertIsNone(model)
            self.assertEqual(stats["status"], "completed")
            self.assertEqual(stats["method"], "binary_parity_conflict")
            self.assertGreaterEqual(stats["derived_binaries"], 6)


if __name__ == '__main__':
    unittest.main()
