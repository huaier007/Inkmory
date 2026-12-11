const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const {DatabaseSync}=require('node:sqlite');
const {downloadCsv,parseCsv}=require('./sync-ecdict.cjs');
async function main(){
 const {buffer,sha}=process.argv[2]?{buffer:fs.readFileSync(process.argv[2]),sha:'0e527e22e0e0d22f012b0ed251a8dddd5891773b'}:await downloadCsv();
 if(crypto.createHash('sha1').update(`blob ${buffer.length}\0`).update(buffer).digest('hex')!==sha)throw Error('CSV Git blob verification failed');
 const file=path.join(__dirname,'data','dictionary.sqlite');if(fs.existsSync(file))throw Error('Database exists; preserve it or move it before rebuilding.');
 const db=new DatabaseSync(file);db.exec('PRAGMA journal_mode=WAL; CREATE TABLE entries(word TEXT PRIMARY KEY COLLATE NOCASE, translation TEXT NOT NULL, data TEXT NOT NULL); CREATE TABLE lemmas(form TEXT COLLATE NOCASE, base TEXT COLLATE NOCASE, PRIMARY KEY(form,base)); CREATE TABLE metadata(key TEXT PRIMARY KEY,value TEXT); BEGIN');
 const entry=db.prepare('INSERT OR IGNORE INTO entries VALUES(?,?,?)'),lemma=db.prepare('INSERT OR IGNORE INTO lemmas VALUES(?,?)');let headers,count=0;
 try{parseCsv(buffer.toString('utf8'),row=>{
  if(!headers){headers=row;return}if(!row[0])return;
  const data=Object.fromEntries(headers.map((h,i)=>[h,row[i]||'']));entry.run(data.word,data.translation,JSON.stringify(data));count++;
  for(const part of (data.exchange||'').split('/')){const at=part.indexOf(':');if(at<0)continue;const type=part.slice(0,at);for(const form of part.slice(at+1).split(',')){if(!form||form.toLowerCase()===data.word.toLowerCase())continue;if(type==='0')lemma.run(data.word,form);else if(['p','d','i','3','s','r','t'].includes(type))lemma.run(form,data.word)}}
 });db.prepare('INSERT INTO metadata VALUES(?,?)').run('git_blob_sha',sha);db.prepare('INSERT INTO metadata VALUES(?,?)').run('entry_count',String(db.prepare('SELECT count(*) n FROM entries').get().n));db.exec('COMMIT; PRAGMA wal_checkpoint(TRUNCATE)');console.log(JSON.stringify({file,count:db.prepare('SELECT count(*) n FROM entries').get().n,sha}));}
 catch(error){db.exec('ROLLBACK');throw error}finally{db.close()}
}
if(require.main===module)main().catch(e=>{console.error(e);process.exitCode=1});
