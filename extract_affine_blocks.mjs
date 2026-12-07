import { residualRankCount } from "./residual_rank_sat.mjs";

// Exact complete parity-block extraction, width <= 3. No semantic guesses.
export function extractAffineBlocks(n, clauses) {
  if (!Number.isSafeInteger(n) || n < 0) throw new RangeError("invalid n");
  const groups = new Map(), normalized = new Map();
  for (const clause of clauses) {
    for (const l of clause) {
      if (!Number.isSafeInteger(l) || l === 0 || Math.abs(l) > n)
        throw new RangeError("invalid literal");
    }
    const unique = new Set(clause);
    if ([...unique].some(l=>unique.has(-l))) continue;
    const c = [...unique].sort((a,b)=>Math.abs(a)-Math.abs(b));
    const key = c.join(",");
    if (normalized.has(key)) continue;
    normalized.set(key,c);
    if (c.length < 1 || c.length > 3) continue;
    const vars = c.map(Math.abs), support=vars.join(",");
    if (!groups.has(support)) groups.set(support,{vars,patterns:new Map()});
    const mask=c.reduce((m,l,i)=>m+(l<0 ? 2**i : 0),0);
    groups.get(support).patterns.set(mask,key);
  }
  const parity=m=>{let p=0;while(m){p^=1;m&=m-1;}return p;};
  const equations=[], consumed=new Set();
  for(const {vars,patterns} of groups.values()){
    for(let p=0;p<2;p++){
      const masks=Array.from({length:2**vars.length},(_,i)=>i).filter(i=>parity(i)===p);
      if(masks.every(i=>patterns.has(i))){
        equations.push({vars,rhs:1-p});
        for(const i of masks) consumed.add(patterns.get(i));
      }
    }
  }
  return {equations,clauses:[...normalized].filter(([key])=>!consumed.has(key)).map(([,c])=>c)};
}
export function countExtractedCNF(n,clauses,maxRank=20){
  const reduced=extractAffineBlocks(n,clauses);
  return {...residualRankCount(n,reduced.equations,reduced.clauses,maxRank),
    extractedEquations:reduced.equations.length,residualClauses:reduced.clauses.length};
}
