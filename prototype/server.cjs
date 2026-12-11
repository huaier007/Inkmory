const http=require('node:http'),fs=require('node:fs'),path=require('node:path');
const {DatabaseSync}=require('node:sqlite');
function createServer(file=path.join(__dirname,'data/dictionary.sqlite')){
 if(!fs.existsSync(file))throw Error('Run node prototype/build-dictionary.cjs first.');
 const db=new DatabaseSync(file,{readOnly:true});
 const exact=db.prepare('SELECT data FROM entries WHERE word=? COLLATE NOCASE');
 const bases=db.prepare('SELECT e.data FROM lemmas l JOIN entries e ON e.word=l.base WHERE l.form=? COLLATE NOCASE AND l.base<>l.form COLLATE NOCASE LIMIT 12');
 const prefix=db.prepare('SELECT data FROM entries WHERE word>=? COLLATE NOCASE AND word<? COLLATE NOCASE ORDER BY word COLLATE NOCASE LIMIT 12');
 const chinese=db.prepare("SELECT data FROM entries WHERE translation LIKE ? ESCAPE '\\' LIMIT 12");
 const count=Number(db.prepare("SELECT value FROM metadata WHERE key='entry_count'").get().value);
 const decode=rows=>rows.map(r=>JSON.parse(r.data));
 const server=http.createServer((req,res)=>{
  const url=new URL(req.url,'http://127.0.0.1');const send=(status,data)=>{res.writeHead(status,{'Content-Type':'application/json; charset=utf-8','Cache-Control':'no-store'});res.end(JSON.stringify(data))};
  if(req.method!=='GET'){send(405,{error:'GET only'});return}
  if(url.pathname==='/api/status'){send(200,{count,source:'ECDICT'});return}
  const q=(url.searchParams.get('q')||url.searchParams.get('word')||'').trim().normalize('NFKC').slice(0,100);
  if(url.pathname==='/api/word'){const row=exact.get(q);if(!row){send(404,{error:'Not found'});return}const data=JSON.parse(row.data);send(200,{entry:data,lemmas:decode(bases.all(q)).filter(e=>e.word.toLowerCase()!==data.word.toLowerCase())});return}
  if(url.pathname==='/api/search'){
   if(!q){send(200,{results:[]});return}const results=new Map(),add=(rows,kind,rank)=>decode(rows).forEach(entry=>{if(!results.has(entry.word.toLowerCase()))results.set(entry.word.toLowerCase(),{word:entry.word,entry,kind,rank})});
   const row=exact.get(q);if(row)add([row],'精确匹配',0);add(bases.all(q),'词干匹配',1);
   if(/[\u3400-\u9fff]/.test(q))add(chinese.all('%'+q.replace(/[\\%_]/g,'\\$&')+'%'),'释义匹配',4);else add(prefix.all(q,q+'\uffff'),'前缀匹配',2);
   send(200,{results:[...results.values()].slice(0,12)});return;
  }
  const relative=decodeURIComponent(url.pathname==='/'?'/index.html':url.pathname),target=path.resolve(__dirname,'.'+relative);
  if(!target.startsWith(__dirname+path.sep)||!/\.(html|js|css)$/.test(target)){res.writeHead(404);res.end();return}
  fs.readFile(target,(error,data)=>{if(error){res.writeHead(404);res.end();return}res.writeHead(200,{'Content-Type':target.endsWith('.html')?'text/html; charset=utf-8':'text/javascript; charset=utf-8'});res.end(data)});
 });server.on('close',()=>db.close());return server;
}
if(require.main===module)createServer().listen(8765,'127.0.0.1',()=>console.log('Inkmory: http://127.0.0.1:8765'));
module.exports={createServer};
