package com.inkmory;

import android.content.Context;
import android.content.Intent;
import android.database.Cursor;
import android.net.Uri;
import android.provider.OpenableColumns;
import android.graphics.PointF;
import android.speech.tts.TextToSpeech;
import android.speech.tts.UtteranceProgressListener;
import android.speech.tts.Voice;
import android.view.View;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;
import io.flutter.plugin.common.StandardMessageCodec;
import io.flutter.plugin.platform.PlatformView;
import io.flutter.plugin.platform.PlatformViewFactory;
import com.google.mlkit.common.model.*;
import com.google.mlkit.vision.digitalink.recognition.*;
import org.json.*;
import java.util.*;
import java.io.*;
import java.util.concurrent.*;
import java.util.regex.*;
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader;
import com.tom_roush.pdfbox.pdmodel.PDDocument;
import com.tom_roush.pdfbox.text.PDFTextStripper;

/** Android services exposed to the Flutter UI. Existing package/data paths are preserved. */
public final class MainActivity extends FlutterActivity {
    private InkCanvasView canvas;
    private LearningDatabase db;
    private TextToSpeech tts;
    private boolean speechReady;
    private DigitalInkRecognizer recognizer;
    private DigitalInkRecognitionModel model;
    private String recognitionInitializationError;
    private boolean closed;
    private final ExecutorService worker=Executors.newSingleThreadExecutor();
    private DictionaryStore dictionary;
    private AppStateStore appState;
    private MethodChannel.Result pdfResult;
    private final Map<String,MethodChannel.Result> speechResults=new ConcurrentHashMap<>();
    private String noteKey="note_json";

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        db = new LearningDatabase(this, new WordLibrary());
        dictionary=new DictionaryStore(this);
        appState=new AppStateStore(this);
        tts = new TextToSpeech(this, status -> { if (status == TextToSpeech.SUCCESS) { speechReady=true; tts.setLanguage(Locale.US); } });
        tts.setOnUtteranceProgressListener(new UtteranceProgressListener(){
            public void onStart(String id){}
            public void onDone(String id){finishSpeech(id,null);}
            public void onError(String id){finishSpeech(id,"Speech playback failed");}
        });
        try {
            DigitalInkRecognitionModelIdentifier id = DigitalInkRecognitionModelIdentifier.fromLanguageTag("en-US");
            if (id != null) {
                model = DigitalInkRecognitionModel.builder(id).build();
                recognizer = DigitalInkRecognition.getClient(DigitalInkRecognizerOptions.builder(model).build());
            }
        } catch (Exception error) {
            recognitionInitializationError=error.toString();
            android.util.Log.e("Inkmory", "Handwriting initialization failed", error);
        }
        engine.getPlatformViewsController().getRegistry().registerViewFactory("inkmory/canvas", new PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            @Override public PlatformView create(Context context, int id, Object args) {
                if(canvas!=null)saveInk();
                if(args instanceof Map){Object key=((Map<?,?>)args).get("noteKey");noteKey=key==null?"note_json":"ink_"+key;}
                final InkCanvasView localCanvas=new InkCanvasView(context);canvas=localCanvas;loadInk();
                if(args instanceof Map){Map<?,?> options=(Map<?,?>)args;if(options.get("paperColor") instanceof Number&&options.get("inkColor") instanceof Number&&options.get("gridColor") instanceof Number)localCanvas.setColors(((Number)options.get("paperColor")).intValue(),((Number)options.get("inkColor")).intValue(),((Number)options.get("gridColor")).intValue());}
                canvas.setChangeListener(() -> saveInk());
                return new PlatformView() {
                    public View getView() { return localCanvas; }
                    public void dispose() { if(canvas==localCanvas){saveInk();canvas=null;} }
                };
            }
        });
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "inkmory/services").setMethodCallHandler((call, result) -> {
            try {
                switch (call.method) {
                    case "loadAppState": background(result,()->{String state=appState.load();if(state!=null)return state;state=getSharedPreferences("inkmory_app",0).getString("state",null);return state!=null?state:legacyState();});break;
                    case "saveAppState": {
                        final String state=call.argument("state");background(result,()->{appState.save(state);return null;});break;
                    }
                    case "dictionaryStatus": background(result,()->dictionary.count());break;
                    case "dictionarySearch": { final String query=call.argument("query");background(result,()->dictionary.search(query==null?"":query));break; }
                    case "dictionaryEntry": { final String word=call.argument("word");background(result,()->dictionary.detail(word));break; }
                    case "importPdf": {
                        if(pdfResult!=null){result.error("busy","PDF picker already open",null);break;}
                        pdfResult=result;Intent picker=new Intent(Intent.ACTION_OPEN_DOCUMENT);picker.setType("application/pdf");picker.addCategory(Intent.CATEGORY_OPENABLE);startActivityForResult(picker,701);break;
                    }
                    case "tasks": result.success(words(db.generateTodayTasks(5))); break;
                    case "mistakes": result.success(words(db.getMistakes())); break;
                    case "speak":
                        speak(call.argument("word"),call.argument("accent"),result);break;
                    case "stopSpeak": cancelSpeech();result.success(null);break;
                    case "undo": if (canvas != null) canvas.undo(); result.success(null); break;
                    case "clear": if (canvas != null) canvas.clearInk(); result.success(null); break;
                    case "eraser": if (canvas != null) canvas.setEraser(Boolean.TRUE.equals(call.argument("enabled"))); result.success(null); break;
                    case "save": saveInk(); result.success(null); break;
                    case "recognize": recognize(result); break;
                    case "answer":
                        Number id = call.argument("id"); Boolean correct = call.argument("correct");
                        db.recordAnswer(id.intValue(), Boolean.TRUE.equals(correct) ? 5 : 1);
                        db.completeTodayTask(id.intValue()); result.success(null); break;
                    default: result.notImplemented();
                }
            } catch (Exception e) { result.error("native", e.getMessage(), null); }
        });
    }
    private interface Work {Object run() throws Exception;}
    private String legacyState() throws Exception {
        // Preserve v0.1 review records in a separate imported plan, without deleting old data.
        try(Cursor count=db.getReadableDatabase().rawQuery("SELECT COUNT(*) FROM reviews",null)){count.moveToFirst();if(count.getInt(0)==0)return null;}
        JSONObject memory=new JSONObject(),activity=new JSONObject();JSONArray words=new JSONArray(),mistakes=new JSONArray();int today=(int)java.time.LocalDate.now().toEpochDay();
        try(Cursor c=db.getReadableDatabase().rawQuery("SELECT w.word,w.meaning,r.due_at,r.repetitions,r.updated_at,m.count FROM words w LEFT JOIN reviews r ON r.word_id=w.id LEFT JOIN mistakes m ON m.word_id=w.id",null)){
            while(c.moveToNext()){String word=c.getString(0);JSONObject entry=new JSONObject().put("word",word).put("translation",c.getString(1));words.put(entry);if(!c.isNull(5))mistakes.put(entry);if(c.isNull(2))continue;
                int last=(int)java.time.Instant.ofEpochMilli(c.getLong(4)).atZone(java.time.ZoneId.systemDefault()).toLocalDate().toEpochDay(),due=(int)java.time.Instant.ofEpochMilli(c.getLong(2)).atZone(java.time.ZoneId.systemDefault()).toLocalDate().toEpochDay();
                memory.put(word,new JSONObject().put("stage",Math.min(4,Math.max(0,c.getInt(3)-1))).put("last",last).put("due",due));String day=String.valueOf(last);JSONArray records=activity.optJSONArray(day);if(records==null){records=new JSONArray();activity.put(day,records);}records.put(word);
            }
        }
        JSONObject plan=new JSONObject().put("id","legacy").put("name","Inkmory · Imported v0.1").put("words",words).put("daily",5).put("startDay",today).put("lessons",new JSONObject()).put("memory",memory);
        return new JSONObject().put("version",2).put("plans",new JSONArray().put(plan)).put("activeId","legacy").put("mistakes",mistakes).put("familiar",new JSONArray()).put("activity",activity).toString();
    }
    private void background(MethodChannel.Result result,Work work){worker.execute(()->{try{Object value=work.run();runOnUiThread(()->result.success(value));}catch(Exception error){runOnUiThread(()->result.error("native",error.getMessage(),null));}});}
    private void finishSpeech(String id,String error){MethodChannel.Result result=speechResults.remove(id);if(result!=null)runOnUiThread(()->{if(error==null)result.success(null);else result.error("tts",error,null);});}
    private void cancelSpeech(){if(tts!=null)tts.stop();for(String id:new ArrayList<>(speechResults.keySet()))finishSpeech(id,"Playback stopped");}
    private void speak(String word,String accent,MethodChannel.Result result){
        if(!speechReady){result.error("tts","English speech engine not ready. Check system TTS settings.",null);return;}
        cancelSpeech();Locale locale="en-GB".equals(accent)?Locale.UK:Locale.US;
        Voice selected=null;Set<Voice> voices=tts.getVoices();if(voices!=null)for(Voice voice:voices)if(voice.getLocale().getLanguage().equals("en")&&voice.getLocale().getCountry().equals(locale.getCountry())){if(selected==null||selected.isNetworkConnectionRequired()&&!voice.isNetworkConnectionRequired())selected=voice;}
        if(selected==null){result.error("tts","Install the selected English accent in system speech settings: "+locale.toLanguageTag(),null);return;}
        tts.setVoice(selected);tts.setSpeechRate(.8f);String id=UUID.randomUUID().toString();speechResults.put(id,result);
        if(tts.speak(word,TextToSpeech.QUEUE_FLUSH,null,id)==TextToSpeech.ERROR)finishSpeech(id,"Speech playback failed");
    }
    @Override protected void onActivityResult(int request,int code,Intent data){
        super.onActivityResult(request,code,data);if(request!=701||pdfResult==null)return;
        final MethodChannel.Result result=pdfResult;pdfResult=null;if(code!=RESULT_OK||data==null||data.getData()==null){result.success(null);return;}
        final Uri uri=data.getData();String filename="Imported PDF";long size=0;
        try(Cursor cursor=getContentResolver().query(uri,new String[]{OpenableColumns.DISPLAY_NAME,OpenableColumns.SIZE},null,null,null)){if(cursor!=null&&cursor.moveToFirst()){filename=cursor.getString(0);if(!cursor.isNull(1))size=cursor.getLong(1);}}
        if(size>50L*1024*1024){result.error("pdf","PDF is larger than 50 MB",null);return;}
        final String name=filename;background(result,()->{
            PDFBoxResourceLoader.init(getApplicationContext());LinkedHashMap<String,Map<String,Object>> found=new LinkedHashMap<>();int pages;
            try(InputStream input=getContentResolver().openInputStream(uri);PDDocument doc=PDDocument.load(input)){
                pages=doc.getNumberOfPages();if(pages>1000)throw new IOException("PDF exceeds 1000 pages");PDFTextStripper stripper=new PDFTextStripper();stripper.setSortByPosition(true);
                Pattern pattern=Pattern.compile("^\\s*(?:[0-9]+[.)]?\\s*)?([A-Za-z][A-Za-z'-]{1,40})\\b");
                for(int page=1;page<=pages;page++){stripper.setStartPage(page);stripper.setEndPage(page);for(String line:stripper.getText(doc).split("\\r?\\n")){Matcher matcher=pattern.matcher(line);if(!matcher.find())continue;String word=matcher.group(1).toLowerCase(Locale.ROOT);if(found.containsKey(word))continue;Map<String,Object> entry=dictionary.entry(word);if(entry!=null)found.put(word,entry);}}
            }
            if(found.isEmpty())throw new IOException("No dictionary words found. Scanned/image PDFs require OCR; use a searchable text PDF.");
            Map<String,Object> imported=new HashMap<>();imported.put("name",name);imported.put("pages",pages);imported.put("entries",new ArrayList<>(found.values()));return imported;
        });
    }
    private List<Map<String, Object>> words(List<LearningDatabase.WordRecord> source) {
        List<Map<String, Object>> rows = new ArrayList<>();
        for (LearningDatabase.WordRecord w : source) {
            Map<String, Object> row = new HashMap<>(); row.put("id", w.id); row.put("word", w.word); row.put("meaning", w.meaning); row.put("mistakes", w.mistakeCount); rows.add(row);
        }
        return rows;
    }
    private void recognize(MethodChannel.Result result) {
        if (canvas == null || canvas.getStrokes().isEmpty()) { result.error("empty", "请先书写单词", null); return; }
        if (recognizer == null) { result.error("model", "手写模型不可用: "+(recognitionInitializationError==null?"未找到英语模型":recognitionInitializationError), null); return; }
        Ink.Builder ink = Ink.builder();
        for (Stroke s : canvas.getStrokes()) {
            Ink.Stroke.Builder stroke = Ink.Stroke.builder();
            for (PointF p : s.points) stroke.addPoint(Ink.Point.create(p.x, p.y));
            if (!s.points.isEmpty()) ink.addStroke(stroke.build());
        }
        Ink snapshot = ink.build();
        RemoteModelManager.getInstance().download(model, new DownloadConditions.Builder().build())
            .addOnSuccessListener(unused -> {
                if (closed) { result.error("closed", "页面已关闭", null); return; }
                recognizer.recognize(snapshot).addOnSuccessListener(recognition -> {
                    List<String> candidates = new ArrayList<>();
                    for (com.google.mlkit.vision.digitalink.common.RecognitionCandidate c : recognition.getCandidates()) candidates.add(c.getText());
                    result.success(candidates);
                }).addOnFailureListener(e -> result.error("recognition", e.getMessage(), null));
            }).addOnFailureListener(e -> result.error("download", "模型下载失败：" + e.getMessage(), null));
    }
    private void saveInk() {
        if (canvas == null) return;
        try {
            JSONArray strokes = new JSONArray();
            for (Stroke s : canvas.getStrokes()) {
                JSONArray points = new JSONArray();
                for (int i=0; i<s.points.size(); i++) { PointF p=s.points.get(i); points.put(new JSONArray().put(p.x).put(p.y).put(s.pressures.get(i))); }
                strokes.put(new JSONObject().put("points", points));
            }
            String old = getSharedPreferences("inkmory_note", 0).getString(noteKey, "{}");
            JSONObject note = new JSONObject(old); note.put("strokes", strokes);
            getSharedPreferences("inkmory_note", 0).edit().putString(noteKey, note.toString()).apply();
        } catch (JSONException ignored) { }
    }
    private void loadInk() {
        try {
            JSONObject note = new JSONObject(getSharedPreferences("inkmory_note", 0).getString(noteKey, "{}"));
            JSONArray strokes = note.optJSONArray("strokes"); List<Stroke> loaded = new ArrayList<>();
            if (strokes != null) for (int i=0;i<strokes.length();i++) {
                Stroke s=new Stroke(); JSONArray points=strokes.getJSONObject(i).getJSONArray("points");
                for(int j=0;j<points.length();j++) { JSONArray p=points.getJSONArray(j); s.points.add(new PointF((float)p.getDouble(0),(float)p.getDouble(1))); s.pressures.add((float)p.optDouble(2,.5)); }
                loaded.add(s);
            }
            canvas.loadStrokes(loaded);
        } catch(JSONException ignored) { }
    }
    @Override protected void onPause() { saveInk();cancelSpeech();super.onPause(); }
    @Override protected void onDestroy() { closed=true;cancelSpeech();if(tts!=null) tts.shutdown();if(recognizer!=null) recognizer.close();if(db!=null) db.close();worker.execute(()->{dictionary.close();appState.close();});worker.shutdown();super.onDestroy(); }
}
