const fs=require('node:fs/promises'),cp=require('node:child_process'),util=require('node:util'),crypto=require('node:crypto');
const run=util.promisify(cp.execFile);
(async()=>{
 const [url,path,totalText,hash]=process.argv.slice(2),total=Number(totalText);
 const prefix=(await fs.stat(path).catch(()=>({size:0}))).size;
 if(prefix>total)throw Error('Invalid partial file');
 const file=await fs.open(path,'a');await file.close();const handle=await fs.open(path,'r+');let cursor=prefix,finished=0;
 try{await Promise.all(Array.from({length:8},async(_,worker)=>{while(cursor<total){const start=cursor,end=Math.min(total-1,cursor+1024*1024-1);cursor=end+1;const part=`build/tts-part-${worker}`;
  await run('curl.exe',['-sS','-L','--fail','--retry','2','--connect-timeout','20','--max-time','120','--range',`${start}-${end}`,'-o',part,url],{windowsHide:true});
  const bytes=await fs.readFile(part);if(bytes.length!==end-start+1)throw Error('Range ignored or truncated');await handle.write(bytes,0,bytes.length,start);console.log(`received ${++finished} chunks`);
 }}));}finally{await handle.close();}
 const digest=crypto.createHash('sha256').update(await fs.readFile(path)).digest('hex');if(digest!==hash)throw Error('SHA256 mismatch '+digest);console.log('SHA256 verified '+digest);
})().catch(e=>{console.error(e);process.exitCode=1;});
