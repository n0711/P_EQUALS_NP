// M14: exact counting for explicit GF(2) equations and residual CNF.
// Variable identifiers are 1..n; repeated XOR terms cancel.
function residualRankCount(n, equations, clauses, maxRank = 20) {
  if (!Number.isSafeInteger(n) || n < 0 ||
      !Number.isSafeInteger(maxRank) || maxRank < 0)
    throw new RangeError("invalid n or maxRank");
  const bit = i => 1n << BigInt(i);
  const variable = v => {
    if (!Number.isSafeInteger(v) || v < 1 || v > n)
      throw new RangeError("invalid variable");
    return v - 1;
  };
  const rows = equations.map(({vars, rhs}) => {
    if (rhs !== 0 && rhs !== 1) throw new RangeError("invalid rhs");
    return {mask: vars.reduce((m,v) => m ^ bit(variable(v)), 0n), rhs};
  });
  const cnf = clauses.map(c => c.map(l => {
    if (!Number.isSafeInteger(l)) throw new RangeError("invalid literal");
    return {i:variable(Math.abs(l)), neg:l<0};
  }));
  const pivots = Array(n).fill(null);
  let r = 0, inconsistent = false;
  for (const row of rows) {
    let {mask, rhs} = row;
    for (let i=0;i<n;i++) if (pivots[i] && (mask & bit(i))) {
      mask ^= pivots[i].mask; rhs ^= pivots[i].rhs;
    }
    if (!mask) { if (rhs) inconsistent = true; continue; }
    let p=0; while (!(mask & bit(p))) p++;
    for (let i=0;i<n;i++) if (pivots[i] && (pivots[i].mask & bit(p))) {
      pivots[i].mask ^= mask; pivots[i].rhs ^= rhs;
    }
    pivots[p] = {mask,rhs}; r++;
  }
  if (inconsistent) return {status:"counted",count:0n,affineRank:r,residualRank:null};
  // Every original variable is an affine function of free coordinates.
  const forms = pivots.map((p,i) => p ?
    {mask:p.mask ^ bit(i), offset:p.rhs} : {mask:bit(i),offset:0});
  const basis = Array(n).fill(null);
  const coefficients = new Map();
  let q=0;
  for (const c of cnf) for (const {i} of c) {
    if (coefficients.has(i)) continue;
    let mask=forms[i].mask, coef=0n;
    for (let j=0;j<n;j++) if (basis[j] && (mask & bit(j))) {
      mask ^= basis[j].mask; coef ^= basis[j].coef;
    }
    if (mask) {
      let p=0; while (!(mask & bit(p))) p++;
      const newBit=bit(q++);
      basis[p]={mask,coef:newBit};
      coef ^= newBit;
    }
    coefficients.set(i,coef);
  }
  if (q > maxRank) return {status:"rank-limit",count:null,affineRank:r,residualRank:q};
  const parity = m => {
    let p=0; while(m) {m &= m-1n; p^=1;} return p;
  };
  let accepted=0n;
  for (let z=0n;z<bit(q);z++) {
    if (cnf.every(c=>c.some(({i,neg})=>
      (forms[i].offset ^ parity(coefficients.get(i)&z) ^ Number(neg)) === 1)))
      accepted++;
  }
  return {status:"counted",count:accepted << BigInt(n-r-q),affineRank:r,residualRank:q};
}

export { residualRankCount };
