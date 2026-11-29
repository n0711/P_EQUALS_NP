"""One-pass, model-preserving resolution of opposite ternary guards."""


def recover_guarded_binaries(clauses):
    """Return original clauses plus implied binaries and their parent certificates.

    Input is validated CNF with signed nonzero integer literals. Tautological
    clauses and clauses of widths other than three do not generate parents.
    Each certificate maps a new binary clause to its two original parents.
    """
    original = [tuple(c) for c in clauses]
    existing = {frozenset(c) for c in original}
    parents = {}
    certificates = {}
    for clause in original:
        lits = frozenset(clause)
        if len(lits) != 3 or len({abs(v) for v in lits}) != 3:
            continue
        for guard in sorted(lits):
            body = tuple(sorted(lits - {guard}))
            key = (body, guard)
            opposite = (body, -guard)
            if opposite in parents and frozenset(body) not in existing:
                certificates[body] = (parents[opposite], clause)
                existing.add(frozenset(body))
            parents.setdefault(key, clause)
    return original + list(certificates), certificates


def guard_resolution_sat(n, clauses, **kwargs):
    """Use the existing exact hybrid with recovered binary consequences."""
    from sat import _validate, verify
    from structural_hybrid_sat import structural_hybrid_sat

    original = _validate(n, clauses)
    augmented, certificates = recover_guarded_binaries(original)
    model, stats = structural_hybrid_sat(n, augmented, **kwargs)
    if model is not None:
        assert verify(n, original, model)
    return model, {**stats, "derived_binaries": len(certificates),
                   "guard_certificates": certificates}
