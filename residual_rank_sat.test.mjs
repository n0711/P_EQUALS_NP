import { residualRankCount } from "./residual_rank_sat.mjs";
import { test } from "node:test";
function runTests(residualRankCount) {
  const check=(a,b)=>{if(a!==b) throw new Error(String(a)+" != "+String(b));};
  const brute=(n,eq,cnf)=>{
    let count=0n;
    for(let a=0;a<2**n;a++){
      const v=i=>(a>>(i-1))&1;
      if(eq.every(e=>e.vars.reduce((p,i)=>p^v(i),0)===e.rhs) &&
         cnf.every(c=>c.some(l=>v(Math.abs(l))^Number(l<0)))) count++;
    }
    return count;
  };
  let s=20261207;
  const rand=k=>{s=(Math.imul(s,1664525)+1013904223)>>>0;return (s>>>16)%k;};
  for(let t=0;t<2000;t++){
    const n=1+rand(8);
    const eq=Array.from({length:rand(8)},()=>({vars:Array.from({length:rand(8)},()=>1+rand(n)),rhs:rand(2)}));
    const cnf=Array.from({length:rand(8)},()=>Array.from({length:rand(5)},()=>(rand(2)?1:-1)*(1+rand(n))));
    const res=residualRankCount(n,eq,cnf);
    check(res.status,"counted");check(res.count,brute(n,eq,cnf));
  }
  check(residualRankCount(100,[],[[1,2,3]]).count,7n<<97n);
  check(residualRankCount(100,[{vars:[1,2],rhs:0},{vars:[2,3],rhs:0}],[[1,2,3]]).count,1n<<97n);
  check(residualRankCount(0,[],[]).count,1n);
  check(residualRankCount(0,[],[[]]).count,0n);
  check(residualRankCount(0,[{vars:[],rhs:1}],[]).count,0n);
  check(residualRankCount(5,[],[[1,2,3]],2).status,"rank-limit");
  check(residualRankCount(5,[],[[1,2,3]],2).count,null);
  let rejected=false;try{residualRankCount(2,[],[[3]])}catch(e){rejected=e instanceof RangeError}check(rejected,true);
  return "2000 oracle comparisons and 8 targeted assertions passed";
}

test("M14 independent oracle and targeted cases",()=>runTests(residualRankCount));
