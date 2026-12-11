// Download the upstream CSV in validated HTTP ranges, then bundle only preview words.
// Generated data files are mechanical outputs; run: node prototype/sync-ecdict.cjs
const fs=require('node:fs');
const path=require('node:path');
const os=require('node:os');
const crypto=require('node:crypto');
const {execFile}=require('node:child_process');
const {promisify}=require('node:util');
const execute=promisify(execFile);
const API='https://api.github.com/repos/skywind3000/ECDICT/contents/';
async function request(file,headers={}){
  const folder=fs.mkdtempSync(path.join(os.tmpdir(),'inkmory-http-')),bodyFile=path.join(folder,'body'),headerFile=path.join(folder,'headers');
  const args=['--http1.1','-fsSL','--retry','2','--connect-timeout','15','--max-time','240','-D',headerFile,'-o',bodyFile,'-H','Accept: application/vnd.github.raw+json'];
  for(const [key,value] of Object.entries(headers))args.push('-H',`${key}: ${value}`);
  args.push(API+file);
  try{await execute(process.platform==='win32'?'curl.exe':'curl',args,{maxBuffer:1024*1024,windowsHide:true})}catch(error){if(!headers.Range||!fs.existsSync(bodyFile)||!fs.statSync(bodyFile).size)throw error}
  const block=fs.readFileSync(headerFile,'utf8').trim().split(/\r?\n\r?\n/).at(-1),lines=block.split(/\r?\n/),status=Number(lines[0].split(' ')[1]);
  const values=new Map(lines.slice(1).map(line=>{const split=line.indexOf(':');return [line.slice(0,split).toLowerCase(),line.slice(split+1).trim()]}));
  const buffer=fs.readFileSync(bodyFile);
  return {status,headers:{get:key=>values.get(key.toLowerCase())},arrayBuffer:async()=>buffer,text:async()=>buffer.toString('utf8')};
}
function parseCsv(text,onRow){
  const rows=[];let row=[],field='',quoted=false;
  const emit=value=>onRow?onRow(value):rows.push(value);
  for(let i=0;i<text.length;i++){
    const ch=text[i];
    if(ch==='"'){if(quoted&&text[i+1]==='"'){field+='"';i++}else quoted=!quoted}
    else if(!quoted&&(ch===','||ch==='\n')){row.push(field.replace(/\r$/,''));field='';if(ch==='\n'){emit(row);row=[]}}
    else field+=ch;
  }
  if(field||row.length){row.push(field.replace(/\r$/,''));emit(row)}
  return rows;
}
async function downloadCsv(){
  const first=await request('ecdict.csv',{'Range':'bytes=0-4095'});
  if(first.status!==206)throw Error('Expected HTTP range support');
  const size=Number(first.headers.get('content-range').split('/')[1]);
  const sha=first.headers.get('etag').replaceAll('"','');await first.arrayBuffer();
  const chunkSize=3*1024*1024,parts=Math.ceil(size/chunkSize);
  const folder=path.join(os.tmpdir(),`inkmory-ecdict-${sha}`);fs.mkdirSync(folder,{recursive:true});
  let next=0,done=0;
  await Promise.all(Array.from({length:16},async()=>{
    while(next<parts){
      const index=next++,start=index*chunkSize,end=Math.min(size-1,start+chunkSize-1);
      const target=path.join(folder,String(index));let buffer=fs.existsSync(target)?fs.readFileSync(target):Buffer.alloc(0),attempts=0;
      while(buffer.length<end-start+1){
        const rangeStart=start+buffer.length;
        const response=await request('ecdict.csv',{'Range':`bytes=${rangeStart}-${end}`,'If-Match':`"${sha}"`});
        if(response.status!==206||response.headers.get('content-range')!==`bytes ${rangeStart}-${end}/${size}`)throw Error('Unexpected range response');
        const part=Buffer.from(await response.arrayBuffer());if(!part.length||++attempts>8)throw Error('Repeated incomplete CSV chunk');
        buffer=Buffer.concat([buffer,part]);fs.writeFileSync(target,buffer);
      }
      if(buffer.length!==end-start+1)throw Error('Invalid CSV chunk length');console.log(`CSV chunk ${++done}/${parts}`);
    }
  }));
  const buffer=Buffer.concat(Array.from({length:parts},(_,i)=>fs.readFileSync(path.join(folder,String(i)))));
  return {buffer,sha};
}
async function main(){
  const cardSource=fs.readFileSync(path.join(__dirname,'word-cards.js'),'utf8');
  const wanted=new Set([...cardSource.matchAll(/^([a-z]+)\|/gm)].map(m=>m[1]));
  const {buffer,sha}=process.argv[2]?{buffer:fs.readFileSync(process.argv[2]),sha:process.argv[3]||'0e527e22e0e0d22f012b0ed251a8dddd5891773b'}:await downloadCsv();
  const actual=crypto.createHash('sha1').update(`blob ${buffer.length}\0`).update(buffer).digest('hex');
  if(actual!==sha)throw Error(`Upstream Git blob checksum mismatch: ${actual} != ${sha}`);
  let header;const entries={};
  parseCsv(buffer.toString('utf8'),row=>{if(!header){header=row;return}if(wanted.has(row[0]))entries[row[0]]=Object.fromEntries(header.map((key,i)=>[key,row[i]||'']))});
  const missing=[...wanted].filter(word=>!entries[word]);if(missing.length)throw Error(`Missing dictionary entries: ${missing.join(', ')}`);
  const metadata={project:'skywind3000/ECDICT',url:'https://github.com/skywind3000/ECDICT',file:'ecdict.csv',gitBlobSha:sha,importedAt:new Date().toISOString(),count:Object.keys(entries).length};
  const output=path.join(__dirname,'data');fs.mkdirSync(output,{recursive:true});
  fs.writeFileSync(path.join(output,'ecdict.js'),'// Generated by sync-ecdict.cjs from upstream ECDICT (MIT).\nconst ECDICT_META='+JSON.stringify(metadata,null,2)+';\nconst ECDICT_ENTRIES='+JSON.stringify(entries,null,2)+';\n');
  if(!fs.existsSync(path.join(output,'ECDICT-LICENSE.txt'))){const license=await request('LICENSE');fs.writeFileSync(path.join(output,'ECDICT-LICENSE.txt'),await license.text())}
  console.log(`Verified Git blob ${sha}; imported ${Object.keys(entries).length} words.`);
}
if(require.main===module)main().catch(error=>{console.error(error);process.exitCode=1});
module.exports={parseCsv,downloadCsv};
