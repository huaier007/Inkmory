const assert=require('node:assert/strict');
const {createServer}=require('./server.cjs');
async function main(){
 const server=createServer();await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
 const origin=`http://127.0.0.1:${server.address().port}`;
 const get=async url=>{const response=await fetch(origin+url);assert.equal(response.status,200,url);return response.json()};
 try{
  const status=await get('/api/status');assert.ok(status.count>700000);
  for(const word of ['apple','photosynthesis','algorithm']){const data=await get('/api/word?word='+word);assert.equal(data.entry.word.toLowerCase(),word);assert.ok(data.entry.translation)}
  for(const [word,base] of [['went','go'],['teeth','tooth'],['played','play'],['running','run']]){
   const results=await get('/api/search?q='+word);assert.ok(results.results.some(row=>row.word.toLowerCase()===base),`${word} -> ${base}`);
   const detail=await get('/api/word?word='+word);assert.ok(detail.lemmas.some(row=>row.word.toLowerCase()===base));
  }
  const original=await get('/api/word?word=photosynthesis');assert.equal(original.lemmas.length,0);
  const english=await get('/api/search?q=APPLE');assert.equal(english.results[0].word.toLowerCase(),'apple');
  const chinese=await get('/api/search?q='+encodeURIComponent('光合作用'));assert.ok(chinese.results.length);
  const empty=await get('/api/search?q=zzzzzzzzzzzzzzzzzzzzzzzzzzz');assert.equal(empty.results.length,0);
  const injection=await get('/api/search?q='+encodeURIComponent("' OR 1=1 --"));assert.equal(injection.results.length,0);
  assert.equal((await fetch(origin+'/')).status,200);
  console.log(`PASS: ${status.count} ECDICT entries; full lookup, Chinese search, irregular/regular lemmas, original-form hiding and static UI`);
 }finally{await new Promise(resolve=>server.close(resolve))}
}
main().catch(e=>{console.error(e);process.exitCode=1});
