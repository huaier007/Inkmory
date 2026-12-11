'use strict';
let interfaceLanguage=readSetting('language','zh-CN');
if(!['zh-CN','en'].includes(interfaceLanguage))interfaceLanguage='zh-CN';
const interfaceText={
'交互原型':'INTERACTIVE PREVIEW','单词':'Words','计划':'Plans','我的':'Me','词':'words','天':'days',
'错词专项 · 根据释义，再记住一次。':'Mistake practice · Recall words from their meanings.',
'返回今日词表':'Back to today','点击调整学习量 ↗':'Edit daily goal ↗','当前词表':'Current list','预计总学习天数':'Estimated total days','本次已完成':'Completed this session',
'今日词表':'New words','复习词表':'Reviews','原型日期预览':'Preview date','停止播放':'Stop playback',
'听写':'Dictation','默写':'Recall','检查默写':'Check answers','听清发音，再把单词写下来。':'Listen, then write the word.',
'英文已隐藏，根据释义在第三列默写。':'English is hidden. Write each word from its meaning.',
'单词 / WORD':'WORD','释义 / MEANING':'MEANING','默写区 / YOUR ANSWER':'YOUR ANSWER','平板正式版支持触控笔手写':'Stylus handwriting in the Android app',
'让坚持，有迹可循。':'See your progress grow.','一本词书，一个节奏，慢慢走得更远。':'One book, your own pace. Keep moving forward.',
'添加计划':'Add plan','本周学习量':'Words studied this week','圆点表示有学习记录，点击日期查看所在周。':'Dots mark study days. Select a date to view its week.',
'按提交检查的单词计数，同一天同一词只计一次。':'Counts submitted words. Each word counts once per day.',
'周一':'Mon','周二':'Tue','周三':'Wed','周四':'Thu','周五':'Fri','周六':'Sat','周日':'Sun',
'我的错词本':'Mistake book','熟词本':'Familiar words','把没记牢的单词，再认真记住一次。':'Give tricky words another chance.',
'已经掌握的词，不再加入听写和默写。':'Known words are excluded from dictation and recall.',
'去复习 →':'Review →','管理 →':'Manage →','点击进入单词页，听写或默写这些没记牢的单词。':'Open Words to practice these mistakes.',
'暂无错词。默写检查后的错误单词会自动收录。':'No mistakes yet. Incorrect answers will appear here.',
'我的学习角落':'Your learning corner','每一个认真记住的单词，都算数。':'Every word you remember matters.',
'你好，小禾。':'Hello, learner.','保持好奇，保持生长。':'Stay curious. Keep growing.','本地学习':'Local learning',
'已坚持天数':'Day streak','连续学习天数，今天尚未学习时保留截至昨天的连续记录。':'Consecutive study days. Your streak through yesterday stays until you study today.',
'更改系统语言':'App language','简体中文':'Simplified Chinese','更改系统主题':'App theme','发音偏好':'Pronunciation',
'美式英语':'American English','英式英语':'British English','关于此原型':'About this preview',
'偏好、词本和学习记录保存在当前浏览器。PDF 文本提取与触控笔识别将在 Flutter 正式版实现。':'Preferences, word books and study records are saved in this browser. PDF extraction and stylus recognition will be available in the Flutter app.',
'开启一本新词书':'Start a new word book','选好词书，定下适合自己的学习节奏。':'Choose a book and set a daily pace that works for you.',
'导入词书':'Import word book','点击选择 PDF 词书':'Choose a PDF book','PDF 格式 · 原型仅预览文件名，不解析内容':'PDF · Preview shows the file name; no text extraction yet',
'计划名称':'Plan name','词书总词数（演示）':'Total words (demo)','每天学习':'Words per day',
'PDF 解析后的真实词数将在正式版自动统计。这里可手动调整演示词数；生成词表时从内置示例词库随机、不重复抽取。':'The app will count words from your PDF. Set a demo total here; lists use unique words from the sample library.',
'取消':'Cancel','创建学习计划 →':'Create plan →','听写，让耳朵先记住':'Listen first. Remember longer.',
'将按今日词表顺序播放英语单词。':'English words play in the order shown in the current list.',
'单词播放间隔':'Interval between words','每词播放次数':'Repetitions per word','开始听写':'Start dictation',
'使用浏览器系统英语语音；若设备未安装英语语音，请先在系统中添加。原型的间隔从当前词播放结束后开始计时。':'Uses system English voices. Install an English voice if needed. The interval starts when each word finishes.',
'找到喜欢的颜色':'Find your favorite colors','选择后即刻应用到全部页面，自动保存。':'Applies to all pages immediately and saves automatically.',
'苔绿纸白':'Forest & Paper','雾蓝晴空':'Misty Blue','浅蔷薇':'Soft Rose','暖砂书页':'Warm Sand','静谧夜读':'Quiet Night',
'选择发音偏好':'Choose pronunciation','单词播放和整组听写都将使用此设置。':'Used for individual words and full dictation sessions.',
'选择':'Select','已选择 ✓':'Selected ✓','需设备安装对应地区的英语语音。若不可用，会提示添加语音，不会悄悄切换为另一种口音。':'Install a voice for your selected accent. If unavailable, you will be prompted; another accent is never substituted.',
'调整每日学习量':'Edit daily goal','每天学习多少个新词':'New words per day','保存并同步':'Save and sync',
'每天可设置 1–100 词。已提交记录保留，复习不占新词名额。原型提供 100 个示例词。':'Choose 1–100 words daily. Submitted records are retained. Reviews are separate. This preview includes 100 sample words.',
'在词表中点击「已熟悉」添加。移出后可重新练习。':'Use “Already familiar” in a word list. Remove a word here to practice it again.',
'暂无熟词。在词表中点击「已熟悉」添加。':'No familiar words yet. Choose “Already familiar” in a word list.',
'已熟悉':'Already familiar','移出熟词本':'Remove','仅更改界面语言，不改变单词释义和英语发音偏好。':'Changes interface language only. Word meanings and your English accent stay unchanged.',
'当前计划':'Current plan','已添加':'Added','进入学习 →':'Start learning →','根据释义默写…':'Recall from meaning…','写下听到的单词…':'Write what you hear…',
'今天没有到期复习词。':'No reviews are due today.','提交今日默写后，系统会自动安排后续复习。':'Submit today’s practice to schedule future reviews.',
'示例词已分配完毕。':'All available sample words have been assigned.',
'原型只有 30 个词；正式版将使用导入词书的完整词库。':'The preview includes 100 sample words. The app will use your full imported book.',
'已加入熟词本，不再安排听写和默写。':'Added to familiar words. Excluded from dictation and recall.',
'已移出熟词本，可重新参加学习与复习。':'Removed from familiar words. Available for learning and review again.',
'每日学习量必须为 1–100 词。':'Daily goal must be between 1 and 100 words.',
'每日学习量已同步至对应计划':'Daily goal synced to the plan',
'计划已创建，今日示例词表已生成':'Plan created. Today’s sample list is ready.',
'错词本还是空的，先去默写并检查一次吧。':'Your mistake book is empty. Submit a recall exercise first.',
'已进入错词专项，根据释义默写单词':'Mistake practice is ready. Recall words from their meanings.',
'日期不能早于当前计划的创建日期。':'Choose a date on or after the plan’s start date.',
'错词专项无需设置每日数量，请先返回今日词表。':'Return to today’s list to edit your daily goal.',
'请输入每日学习量。':'Enter a daily word count.','请选择 PDF 文件':'Choose a PDF file.',
'今日单词已播放完成':'All words have finished playing.',
'浏览器未允许本地保存，本次设置仍然生效。':'Browser storage is unavailable. Settings apply for this session.',
'当前浏览器不支持语音播放，请使用 Chrome 或 Edge':'Speech is unavailable. Try Chrome or Edge.',
'浏览器禁止播放，请重新点击开始。':'Playback was blocked. Select Start again.',
'语音不可用，请检查系统英语语音。':'Speech unavailable. Check your system English voices.',
'准备播放…':'Preparing playback…','关闭':'Close','上个月':'Previous month','下个月':'Next month',
'预览学习日期':'Preview study date','更改当前词书每日学习量':'Edit this book’s daily goal',
'本周每日学习单词数量条形图':'Bar chart of words studied each day this week',
'原型提供 100 个示例词；正式版将使用导入词书的完整词库。':'The preview includes 100 sample words. The app will use your full imported book.',
'当前词表暂无可练习单词。':'No words to practice in this list.',
'单词卡':'Word card','英式':'British','美式':'American','播放发音':'Play pronunciation','释义':'Meaning','常见搭配':'Common collocations','例句':'Example sentence','正在播放…':'Playing…','播放单词发音':'Play word pronunciation',
'词形变化':'Word forms','过去式':'Past tense','过去分词':'Past participle','现在分词':'Present participle','第三人称单数':'Third-person singular','复数':'Plural','比较级':'Comparative','最高级':'Superlative','原形':'Base form','暂无词形记录':'No inflection data','音标暂缺':'Phonetic unavailable',
'中考':'Middle school','高考':'College entrance','四级':'CET-4','六级':'CET-6','考研':'Postgraduate entrance','雅思':'IELTS','托福':'TOEFL',
'音标、释义及词形来源：':'Phonetics, definitions and inflections:',
'搭配、搭配释义与双语例句为生成的学习内容，不属于 ECDICT 原始数据。':'Collocations, their Chinese meanings and bilingual examples are generated learning content, not original ECDICT data.',
'词典音标以英式为主；英／美切换仅改变语音播放，不代表独立的双口音音标。':'Dictionary phonetics are mainly British. Accent selection changes audio only, not the displayed phonetic transcription.',
'近义词':'Synonyms','反义词':'Antonyms','此词义暂无常用直接反义词。':'No common direct antonym for this sense.',
'按所示词义整理，不一定能在所有语境中互换；无常用直接反义词时不强行配对。':'Grouped by the indicated sense; words are not interchangeable in every context. Direct antonyms are only listed when appropriate.',
'搭配、搭配释义、双语例句与近反义词为生成的学习内容，不属于 ECDICT 原始数据。':'Collocations, their glosses, bilingual examples, synonyms and antonyms are generated learning content, not original ECDICT data.',
'查词':'Look up','查单词、词形或中文释义…':'Search words, inflections or Chinese meanings…',
'输入要查询的单词或释义':'Enter a word or meaning','清空查询':'Clear search',
'离线词典 · 当前收录 100 个示例词，支持英文、词形和中文释义查询。':'Offline dictionary · 100 sample words. Search English, inflections or Chinese meanings.',
'本地示例词库未收录此词，请尝试其他单词或中文释义。':'Not found in the local sample dictionary. Try another word or Chinese meaning.',
'精确匹配':'Exact match','词形匹配':'Inflection','前缀匹配':'Prefix','包含匹配':'Contains','释义匹配':'Meaning','相近拼写':'Similar spelling',
'词干匹配':'Lemma match','词干／原形':'Lemma / base form','依据 ECDICT 词形还原；这里的词干指单词原形，不是词根词缀拆解。':'Lemmatized using ECDICT. This is the dictionary base form, not an etymological root.',
'正在查询 ECDICT…':'Searching ECDICT…','词库中未找到该词。':'Word not found.','词典服务暂不可用，请重试。':'Dictionary service unavailable. Please retry.',
'ECDICT 未收录此查询，请尝试其他拼写或释义。':'No ECDICT match. Try another spelling or meaning.',
'完整词典服务未连接，当前仅查询 100 个示例词。请启动本地词典服务。':'Full dictionary service is disconnected. Only 100 samples are available. Start the local dictionary server.',
'当前为文件预览，仅查询 100 个示例词。':'File preview: 100 samples only.','打开 ECDICT 完整词典':'Open full ECDICT dictionary',
'此词暂无补充例句。':'No supplementary example yet.','此词暂无补充搭配。':'No supplementary collocations yet.','此词暂无补充近义词。':'No supplementary synonyms yet.',
'已熟悉 ✓':'Familiar ✓','加入熟词本':'Add to familiar words',
'暂无熟词。在单词卡中点击「已熟悉」添加。':'No familiar words yet. Select “Already familiar” on a word card.',
'在单词卡中点击「已熟悉」添加。移出后可重新练习。':'Select “Already familiar” on a word card. Remove it here to practice again.',
};
const dynamicText=[
[/^(\d+) 词$/,m=>`${m[1]} words`], [/^(\d+) 秒$/,m=>`${m[1]} seconds`], [/^(\d+) 次$/,m=>`${m[1]} times`],
[/^(.+) · 共 ([\d,]+) 词 · 每天 (\d+) 词$/,m=>`${m[1]} · ${m[2]} words · ${m[3]} per day`],
[/^([\d,]+) 词 · 每日 (\d+) 词 · 预计 (\d+) 天$/,m=>`${m[1]} words · ${m[2]} per day · ${m[3]} days`],
[/^已学 (\d+) 词 · 到期复习 (\d+) 词$/,m=>`${m[1]} studied · ${m[2]} reviews due`],
[/^(今日新词|到期复习|错词专项) · 共 (\d+) 个单词$/,m=>`${{'今日新词':'New words','到期复习':'Due reviews','错词专项':'Mistake practice'}[m[1]]} · ${m[2]} words`],
[/^共 ([\d,]+) 词，每天 (\d+) 词，预计总学习天数 (\d+) 天。$/,m=>`${m[1]} words, ${m[2]} per day. Estimated total: ${m[3]} days.`],
[/^今天已提交 (\d+) 词，每日数量不能少于已学习数量。$/,m=>`${m[1]} words submitted today. Your goal cannot be lower than this.`],
[/^正在听写 · 第 (\d+) \/ (\d+) 词 · 第 (\d+) \/ (\d+) 次$/,m=>`Dictation · Word ${m[1]} / ${m[2]} · Repeat ${m[3]} / ${m[4]}`],
[/^第 (\d+) 词播放完成 · (\d+) 秒后播放下一词$/,m=>`Word ${m[1]} finished · Next word in ${m[2]} seconds`],
[/^本次答对 (\d+) \/ (\d+) 词(.*)$/,m=>`${m[1]} / ${m[2]} correct. ${m[3].includes('全部正确')?'All correct! Mastered words are removed from the mistake book.':'Practice mistakes from the Plans page.'}`],
[/^设备未加载(英式|美式)英语语音，请在系统添加对应语音后重试。$/,m=>`${m[1]==='英式'?'British':'American'} English voice unavailable. Add it in system settings and try again.`],
[/^已切换为(英式|美式)英语$/,m=>`Switched to ${m[1]==='英式'?'British':'American'} English`],
[/^从今天开始，预计 (.+) 完成。$/,m=>`Starting today. Estimated completion: ${m[1]}.`],
[/^播放第(\d+)个单词$/,m=>`Play word ${m[1]}`], [/^(.+)的英文拼写$/,m=>`English spelling for ${m[1]}`],
[/^标记 (.+) 为熟词$/,m=>`Mark ${m[1]} as familiar`],
[/^查看 (.+) 的单词卡$/,m=>`Open word card for ${m[1]}`],
[/^此处词义：(.+)$/,m=>`Sense: ${m[1]}`],
[/^找到 (\d+) 个候选词，点击查看单词卡。$/,m=>`${m[1]} suggestions. Select a word to open its card.`],
[/^ECDICT 完整词库 · ([\d,]+) 词条 · 支持英文、词干和中文释义查询。$/,m=>`Full ECDICT · ${m[1]} entries · English, lemma and Chinese meaning search.`],
[/^按照这个节奏，预计$/,()=> 'At this pace, finish in'], [/^天学完。$/,()=> 'days.'],
[/^今日$/,()=> 'Current list:'], [/^词，跟着自己的节奏来。$/,()=> 'words. Go at your own pace.'],
];
function translateText(source,lang=interfaceLanguage){
  if(lang!=='en')return source.replace('原型只有 30 个词；正式版将使用导入词书的完整词库。','原型提供 100 个示例词；正式版将使用导入词书的完整词库。');
  const text=source.trim();let output=interfaceText[text];
  if(output===undefined){for(const [regex,format] of dynamicText){const match=text.match(regex);if(match){output=format(match);break}}}
  return output===undefined?source:source.replace(text,output);
}
const translatedNodes=new WeakMap(),translatedAttributes=new WeakMap();
let languageObserver;
function translateInterface(){
  if(!document.createTreeWalker)return;
  languageObserver?.disconnect();
  const walker=document.createTreeWalker(document.body,NodeFilter.SHOW_TEXT);let node;
  while((node=walker.nextNode())){
    if(node.parentElement?.closest('script,style,.meaning,.english,.phonetic,#bookTitle,#editBookName,.plancard h3,.familiar-row b,.familiar-row p,#cardWord,#cardMeaning,#cardDefinition,#cardCollocations,#cardExample,#cardExampleTranslation,.relation-chip small,.lookup-result small'))continue;
    const previous=translatedNodes.get(node);const source=previous&&node.nodeValue===previous.output?previous.source:node.nodeValue;
    const output=translateText(source);if(node.nodeValue!==output)node.nodeValue=output;translatedNodes.set(node,{source,output});
  }
  document.querySelectorAll('[placeholder],[aria-label],[title]').forEach(element=>{
    const saved=translatedAttributes.get(element)||{};
    for(const attr of ['placeholder','aria-label','title']){const value=element.getAttribute(attr);if(value===null)continue;const prior=saved[attr];const source=prior&&prior.output===value?prior.source:value;const output=translateText(source);if(output!==value)element.setAttribute(attr,output);saved[attr]={source,output}}
    translatedAttributes.set(element,saved);
  });
  languageObserver?.observe(document.body,{subtree:true,childList:true,characterData:true,attributes:true,attributeFilter:['placeholder','aria-label','title']});
}
function applyLanguage(lang,persist=true){
  if(!['zh-CN','en'].includes(lang))return;interfaceLanguage=lang;document.documentElement.lang=lang;
  $('languageLabel').textContent=lang==='en'?'English':'简体中文';
  $('date').textContent=new Date().toLocaleDateString(lang==='en'?'en-US':'zh-CN',{month:'long',day:'numeric',weekday:'long'});
  document.querySelectorAll('[data-language]').forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.language===lang)));
  if(persist)saveSetting('language',lang);translateInterface();
}
$('chooseLanguage').onclick=()=>$('languageDialog').showModal();
document.querySelectorAll('[data-language]').forEach(b=>b.onclick=()=>{applyLanguage(b.dataset.language);$('languageDialog').close()});
if(typeof MutationObserver!=='undefined')languageObserver=new MutationObserver(translateInterface);
applyLanguage(interfaceLanguage,false);
