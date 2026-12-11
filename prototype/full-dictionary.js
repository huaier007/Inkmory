'use strict';
let fullDictionaryReady=false,searchRequest=0,cardRequest=0;
if(document.querySelector)$('wordCard').querySelector('.source-note').before($('cardLemmaTemplate').content.cloneNode(true));
if($('wordCard').addEventListener)$('wordCard').addEventListener('close',()=>{cardRequest++});
function setLemmaLinks(word,lemmas){
 const section=$('cardLemmaSection');if(!section)return;
 const unique=[...new Map(lemmas.filter(e=>e.word.toLowerCase()!==word.toLowerCase()).map(e=>[e.word.toLowerCase(),e])).values()];
 section.classList.toggle('hidden',!unique.length);$('cardLemmas').innerHTML=unique.map(entry=>`<button class="relation-chip" data-lemma="${escape(entry.word)}"><span>${escape(entry.word)}</span><small>${escape(dictionaryLines(entry.translation).split('\n')[0])}</small></button>`).join('');
 document.querySelectorAll('[data-lemma]').forEach(button=>button.onclick=()=>openWordCard(button.dataset.lemma));
}
const localCard=openWordCard;
openWordCard=async function(word){
 const ticket=++cardRequest;stopAudio();
 if(!fullDictionaryReady){localCard(word);const roots=[];const own=ECDICT_ENTRIES[word];for(const part of (own?.exchange||'').split('/'))if(part.startsWith('0:'))for(const base of part.slice(2).split(','))if(ECDICT_ENTRIES[base])roots.push(ECDICT_ENTRIES[base]);setLemmaLinks(word,roots);return}
 try{const response=await fetch('/api/word?word='+encodeURIComponent(word));if(!response.ok)throw Error('词库中未找到该词。');const data=await response.json();if(ticket!==cardRequest)return;ECDICT_ENTRIES[data.entry.word]=data.entry;localCard(data.entry.word);setLemmaLinks(data.entry.word,data.lemmas)}catch(error){if(ticket===cardRequest)toast(error.message)}
};
const localLookup=lookup;
lookup=function(query,submit=false){
 const ticket=++searchRequest;if(!fullDictionaryReady)return localLookup(query,submit);
 const q=normalizeLookup(query);lookupSelection=-1;$('lookupPanel').classList.toggle('hidden',!q);if(!q){lookupMatches=[];$('lookupResults').innerHTML='';return}
 $('lookupStatus').textContent='正在查询 ECDICT…';
 return fetch('/api/search?q='+encodeURIComponent(q)).then(response=>{if(!response.ok)throw Error('词典服务暂不可用，请重试。');return response.json()}).then(data=>{
  if(ticket!==searchRequest)return;lookupMatches=data.results;
  $('lookupStatus').textContent=lookupMatches.length?`找到 ${lookupMatches.length} 个候选词，点击查看单词卡。`:'ECDICT 未收录此查询，请尝试其他拼写或释义。';
  $('lookupResults').innerHTML=lookupMatches.map((r,i)=>`<button type="button" class="lookup-result" data-lookup-result="${i}"><strong>${escape(r.word)}</strong><small>${escape(dictionaryLines(r.entry.translation).split('\n')[0].slice(0,95))}</small><em>${r.kind}</em></button>`).join('');
  document.querySelectorAll('[data-lookup-result]').forEach(b=>b.onclick=()=>openWordCard(lookupMatches[Number(b.dataset.lookupResult)].word));
  if(submit&&lookupMatches[0]?.rank<=1)return openWordCard(lookupMatches[0].word);
 }).catch(error=>{if(ticket===searchRequest){lookupMatches=[];$('lookupResults').innerHTML='';$('lookupStatus').textContent=error.message}});
};
if(typeof fetch==='function'&&typeof location!=='undefined'&&/^https?:$/.test(location.protocol))fetch('/api/status').then(r=>{if(!r.ok)throw Error();return r.json()}).then(status=>{
 fullDictionaryReady=true;const hint=document.querySelector('.lookup-hint');hint.textContent=`ECDICT 完整词库 · ${status.count.toLocaleString()} 词条 · 支持英文、词干和中文释义查询。`;
 if($('lookupInput').value)lookup($('lookupInput').value);
}).catch(()=>{const hint=document.querySelector('.lookup-hint');hint.textContent='完整词典服务未连接，当前仅查询 100 个示例词。请启动本地词典服务。'});
if(typeof location!=='undefined'&&location.protocol==='file:')document.querySelector('.lookup-hint').innerHTML='当前为文件预览，仅查询 100 个示例词。<a href="http://127.0.0.1:8765">打开 ECDICT 完整词典</a>';
