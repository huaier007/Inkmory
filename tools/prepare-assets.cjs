const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),zlib=require('node:zlib');
const {pipeline}=require('node:stream/promises');
async function main(){
 const context=vm.createContext({});
 const read=name=>fs.readFileSync(path.join('prototype',name),'utf8');
 vm.runInContext(read('data/ecdict.js'),context);vm.runInContext(read('collocations.js'),context);
 vm.runInContext(read('word-cards.js').split('let selectedCardWord=')[0],context);
 vm.runInContext(read('word-tools.js').split('if(document.querySelector)')[0],context);
 const data=vm.runInContext(`JSON.stringify({sample:Object.values(ECDICT_ENTRIES),supplements:Object.fromEntries(Object.entries(wordCardData).map(([word,d])=>[word,{...d,collocations:d.collocations.map((text,i)=>({text,translation:collocationGlosses[word][i]})),...wordRelations[word]}]))})`,context);
 fs.mkdirSync('assets',{recursive:true});fs.writeFileSync('assets/learning.json',data);fs.copyFileSync('prototype/data/ECDICT-LICENSE.txt','assets/ECDICT-LICENSE.txt');
 const dest='android/app/src/main/assets/dictionary.pack';fs.mkdirSync(path.dirname(dest),{recursive:true});
 await pipeline(fs.createReadStream('prototype/data/dictionary.sqlite'),zlib.createGzip({level:9}),fs.createWriteStream(dest));console.log(`Prepared ${dest}: ${fs.statSync(dest).size} bytes`);
}
main().catch(e=>{console.error(e);process.exitCode=1});
