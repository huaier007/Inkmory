package com.inkmory;

import android.content.Context;
import android.graphics.PointF;
import android.speech.tts.TextToSpeech;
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

/** Android services exposed to the Flutter UI. Existing package/data paths are preserved. */
public final class MainActivity extends FlutterActivity {
    private InkCanvasView canvas;
    private LearningDatabase db;
    private TextToSpeech tts;
    private boolean speechReady;
    private DigitalInkRecognizer recognizer;
    private DigitalInkRecognitionModel model;
    private boolean closed;

    @Override public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        db = new LearningDatabase(this, new WordLibrary());
        tts = new TextToSpeech(this, status -> { if (status == TextToSpeech.SUCCESS) speechReady = tts.setLanguage(Locale.US) >= 0; });
        try {
            DigitalInkRecognitionModelIdentifier id = DigitalInkRecognitionModelIdentifier.fromLanguageTag("en-US");
            if (id != null) {
                model = DigitalInkRecognitionModel.builder(id).build();
                recognizer = DigitalInkRecognition.getClient(DigitalInkRecognizerOptions.builder(model).build());
            }
        } catch (Exception ignored) { }
        engine.getPlatformViewsController().getRegistry().registerViewFactory("inkmory/canvas", new PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            @Override public PlatformView create(Context context, int id, Object args) {
                canvas = new InkCanvasView(context); loadInk();
                canvas.setChangeListener(() -> saveInk());
                return new PlatformView() {
                    public View getView() { return canvas; }
                    public void dispose() { saveInk(); }
                };
            }
        });
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "inkmory/services").setMethodCallHandler((call, result) -> {
            try {
                switch (call.method) {
                    case "tasks": result.success(words(db.generateTodayTasks(5))); break;
                    case "mistakes": result.success(words(db.getMistakes())); break;
                    case "speak":
                        if (!speechReady) { result.error("tts", "英语语音引擎未就绪，请检查系统语音设置", null); break; }
                        tts.speak(call.argument("word"), TextToSpeech.QUEUE_FLUSH, null, "word"); result.success(null); break;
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
    private List<Map<String, Object>> words(List<LearningDatabase.WordRecord> source) {
        List<Map<String, Object>> rows = new ArrayList<>();
        for (LearningDatabase.WordRecord w : source) {
            Map<String, Object> row = new HashMap<>(); row.put("id", w.id); row.put("word", w.word); row.put("meaning", w.meaning); row.put("mistakes", w.mistakeCount); rows.add(row);
        }
        return rows;
    }
    private void recognize(MethodChannel.Result result) {
        if (canvas == null || canvas.getStrokes().isEmpty()) { result.error("empty", "请先书写单词", null); return; }
        if (recognizer == null) { result.error("model", "手写模型不可用", null); return; }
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
            String old = getSharedPreferences("inkmory_note", 0).getString("note_json", "{}");
            JSONObject note = new JSONObject(old); note.put("strokes", strokes);
            getSharedPreferences("inkmory_note", 0).edit().putString("note_json", note.toString()).apply();
        } catch (JSONException ignored) { }
    }
    private void loadInk() {
        try {
            JSONObject note = new JSONObject(getSharedPreferences("inkmory_note", 0).getString("note_json", "{}"));
            JSONArray strokes = note.optJSONArray("strokes"); List<Stroke> loaded = new ArrayList<>();
            if (strokes != null) for (int i=0;i<strokes.length();i++) {
                Stroke s=new Stroke(); JSONArray points=strokes.getJSONObject(i).getJSONArray("points");
                for(int j=0;j<points.length();j++) { JSONArray p=points.getJSONArray(j); s.points.add(new PointF((float)p.getDouble(0),(float)p.getDouble(1))); s.pressures.add((float)p.optDouble(2,.5)); }
                loaded.add(s);
            }
            canvas.loadStrokes(loaded);
        } catch(JSONException ignored) { }
    }
    @Override protected void onPause() { saveInk(); super.onPause(); }
    @Override protected void onDestroy() { closed=true; if(tts!=null) tts.shutdown(); if(recognizer!=null) recognizer.close(); if(db!=null) db.close(); super.onDestroy(); }
}
