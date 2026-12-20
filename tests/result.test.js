const test = require('node:test'), assert = require('node:assert/strict');
const ctx = { angular:{module:()=>({controller(){}})}, io:{connect(){}}, document:{getElementById(){}} };
require('node:vm').runInNewContext(require('node:fs').readFileSync('application/result/views/app.js','utf8'),ctx);
for(const [a,b,p] of [[1,0,100],[1,1,50],[0,1,0],[2,1,67]]){
  test('Cats share for '+a+' vs '+b,()=>{
    const out=ctx.getPercentages(a,b);
    assert.equal(out.a,p); assert.equal(out.b,100-p);
  });
}
