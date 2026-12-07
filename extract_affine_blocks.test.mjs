import { test } from "node:test";
import { extractAffineBlocks,countExtractedCNF } from "./extract_affine_blocks.mjs";
function checks(extractAffineBlocks,countExtractedCNF){
  const check=(a,b)=>{if(a!==b) throw new Error(String(a)+" != "+String(b));};
  const brute=(n,cnf)=>{let c=0n;for(let a=0;a<2**n;a++)
    if(cnf.every(cl=>cl.some(l=>((a>>(Math.abs(l)-1))&1)^Number(l<0))))c++;
    return c;};
  const parity=x=>{let p=0;while(x){p^=1;x&=x-1;}return p;};
  const block=(vars,rhs)=>Array.from({length:2**vars.length},(_,i)=>i)
    .filter(i=>parity(i)!==rhs).map(i=>vars.map((v,j)=>i&(1<<j)?-v:v));
  // Exhaust every possible set of signed clauses on a 3-variable support.
  const patterns=Array.from({length:8},(_,i)=>[1,2,3].map((v,j)=>i&(1<<j)?-v:v));
  for(let m=0;m<256;m++){
    const c=patterns.filter((_,i)=>m&(1<<i));
    check(countExtractedCNF(3,c).count,brute(3,c));
  }
  let s=20261207;const rand=k=>{s=(Math.imul(s,1664525)+1013904223)>>>0;return(s>>>16)%k;};
  for(let t=0;t<1200;t++){
    const n=3+rand(5),cnf=[];
    for(let j=0;j<3;j++){
      const v=[...new Set(Array.from({length:1+rand(3)},()=>1+rand(n)))];
      cnf.push(...block(v,rand(2)));
    }
    for(let j=0;j<5;j++)cnf.push(Array.from({length:rand(5)},()=>(rand(2)?1:-1)*(1+rand(n))));
    check(countExtractedCNF(n,cnf).count,brute(n,cnf));
  }
  const eqChain=Array.from({length:99},(_,i)=>block([i+1,i+2],0)).flat();
  const r=countExtractedCNF(100,[...eqChain,[1,2,3]],1);
  check(r.count,1n);check(r.residualRank,1);check(r.extractedEquations,99);
  check(countExtractedCNF(3,[...block([1,2,3],0),...block([1,2,3],1)]).count,0n);
  check(countExtractedCNF(2,[[1,-1],[2,2],[2]]).count,2n);
  check(countExtractedCNF(0,[[]]).count,0n);
  check(countExtractedCNF(5,[[1,2,3]],2).status,"rank-limit");
  check(extractAffineBlocks(3,block([1,2,3],1).slice(0,3)).equations.length,0);
  return "1456 oracle comparisons and 8 targeted assertions passed";
}

test("M14 mixed CNF extraction oracle checks",()=>checks(extractAffineBlocks,countExtractedCNF));
