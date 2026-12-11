package com.inkmory;

import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.database.sqlite.SQLiteOpenHelper;

import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Locale;

/** Local learning store and SM-2 scheduling engine. */
public final class LearningDatabase extends SQLiteOpenHelper {
    private static final String NAME = "inkmory_learning.db";
    private static final int VERSION = 1;
    private final WordLibrary library;

    public static final class WordRecord {
        public final int id;
        public final String word;
        public final String meaning;
        public final int mistakeCount;
        WordRecord(int id, String word, String meaning, int mistakeCount) {
            this.id = id; this.word = word; this.meaning = meaning; this.mistakeCount = mistakeCount;
        }
    }

    public LearningDatabase(Context context, WordLibrary library) {
        super(context.getApplicationContext(), NAME, null, VERSION);
        this.library = library;
    }

    @Override public void onCreate(SQLiteDatabase db) {
        db.execSQL("CREATE TABLE words (id INTEGER PRIMARY KEY, word TEXT NOT NULL UNIQUE, meaning TEXT NOT NULL)");
        db.execSQL("CREATE TABLE reviews (word_id INTEGER PRIMARY KEY, due_at INTEGER NOT NULL, interval_days INTEGER NOT NULL DEFAULT 0, ease REAL NOT NULL DEFAULT 2.5, repetitions INTEGER NOT NULL DEFAULT 0, lapses INTEGER NOT NULL DEFAULT 0, last_quality INTEGER NOT NULL DEFAULT 0, updated_at INTEGER NOT NULL, FOREIGN KEY(word_id) REFERENCES words(id))");
        db.execSQL("CREATE TABLE daily_tasks (task_date TEXT NOT NULL, word_id INTEGER NOT NULL, position INTEGER NOT NULL, status TEXT NOT NULL DEFAULT 'pending', PRIMARY KEY(task_date, word_id), FOREIGN KEY(word_id) REFERENCES words(id))");
        db.execSQL("CREATE TABLE mistakes (word_id INTEGER PRIMARY KEY, count INTEGER NOT NULL DEFAULT 1, last_missed_at INTEGER NOT NULL, FOREIGN KEY(word_id) REFERENCES words(id))");
        seedWords(db);
    }

    private void seedWords(SQLiteDatabase db) {
        List<WordLibrary.Entry> entries = library.all();
        for (int i = 0; i < entries.size(); i++) {
            ContentValues values = new ContentValues(); values.put("id", i + 1); values.put("word", entries.get(i).word); values.put("meaning", entries.get(i).meaning);
            db.insertWithOnConflict("words", null, values, SQLiteDatabase.CONFLICT_IGNORE);
        }
    }

    @Override public void onUpgrade(SQLiteDatabase db, int oldVersion, int newVersion) { }

    public List<WordRecord> generateTodayTasks(int limit) {
        SQLiteDatabase db = getWritableDatabase(); String date = today();
        try (Cursor existing = db.rawQuery("SELECT COUNT(*) FROM daily_tasks WHERE task_date=?", new String[]{date})) {
            if (existing.moveToFirst() && existing.getInt(0) > 0) return getPendingToday();
        }
        Cursor due = db.rawQuery("SELECT w.id FROM words w LEFT JOIN reviews r ON r.word_id=w.id WHERE r.word_id IS NULL OR r.due_at<=? ORDER BY CASE WHEN r.word_id IS NULL THEN 1 ELSE 0 END, r.due_at, w.id LIMIT ?", new String[]{String.valueOf(System.currentTimeMillis()), String.valueOf(limit)});
        int position = 0;
        try {
            while (due.moveToNext()) {
                ContentValues task = new ContentValues(); task.put("task_date", date); task.put("word_id", due.getInt(0)); task.put("position", position++); task.put("status", "pending");
                db.insertWithOnConflict("daily_tasks", null, task, SQLiteDatabase.CONFLICT_IGNORE);
            }
        } finally { due.close(); }
        return getPendingToday();
    }

    public List<WordRecord> getPendingToday() {
        Cursor cursor = getReadableDatabase().rawQuery("SELECT w.id,w.word,w.meaning,COALESCE(m.count,0) FROM daily_tasks t JOIN words w ON w.id=t.word_id LEFT JOIN mistakes m ON m.word_id=w.id WHERE t.task_date=? AND t.status='pending' ORDER BY t.position", new String[]{today()});
        return readWords(cursor);
    }

    public List<WordRecord> getMistakes() {
        Cursor cursor = getReadableDatabase().rawQuery("SELECT w.id,w.word,w.meaning,m.count FROM mistakes m JOIN words w ON w.id=m.word_id ORDER BY m.last_missed_at DESC", null);
        return readWords(cursor);
    }

    public WordRecord getWordById(int wordId) {
        Cursor cursor = getReadableDatabase().rawQuery("SELECT w.id,w.word,w.meaning,COALESCE(m.count,0) FROM words w LEFT JOIN mistakes m ON m.word_id=w.id WHERE w.id=?", new String[]{String.valueOf(wordId)});
        List<WordRecord> words = readWords(cursor);
        return words.isEmpty() ? null : words.get(0);
    }

    public void completeTodayTask(int wordId) {
        ContentValues values = new ContentValues(); values.put("status", "done");
        getWritableDatabase().update("daily_tasks", values, "task_date=? AND word_id=?", new String[]{today(), String.valueOf(wordId)});
    }

    /** SM-2 quality is 5 for a correct spelling and 1 for an incorrect spelling. */
    public void recordAnswer(int wordId, int quality) {
        SQLiteDatabase db = getWritableDatabase();
        Review review = readReview(db, wordId);
        long now = System.currentTimeMillis(); int interval; int repetitions; int lapses = review.lapses;
        float ease = review.ease;
        if (quality < 3) {
            repetitions = 0; interval = 1; lapses++;
            ease = Math.max(1.3f, ease - 0.2f);
            addMistake(db, wordId, now);
        } else {
            repetitions = review.repetitions + 1;
            if (repetitions == 1) interval = 1;
            else if (repetitions == 2) interval = 6;
            else interval = Math.max(1, Math.round(review.intervalDays * ease));
            ease = Math.max(1.3f, ease + (0.1f - (5 - quality) * (0.08f + (5 - quality) * 0.02f)));
            db.delete("mistakes", "word_id=?", new String[]{String.valueOf(wordId)});
        }
        ContentValues values = new ContentValues(); values.put("word_id", wordId); values.put("due_at", now + interval * 24L * 60L * 60L * 1000L); values.put("interval_days", interval); values.put("ease", ease); values.put("repetitions", repetitions); values.put("lapses", lapses); values.put("last_quality", quality); values.put("updated_at", now);
        db.insertWithOnConflict("reviews", null, values, SQLiteDatabase.CONFLICT_REPLACE);
    }

    private void addMistake(SQLiteDatabase db, int wordId, long now) {
        Cursor cursor = db.rawQuery("SELECT count FROM mistakes WHERE word_id=?", new String[]{String.valueOf(wordId)});
        int count = 0; try { if (cursor.moveToFirst()) count = cursor.getInt(0); } finally { cursor.close(); }
        ContentValues values = new ContentValues(); values.put("word_id", wordId); values.put("count", count + 1); values.put("last_missed_at", now);
        db.insertWithOnConflict("mistakes", null, values, SQLiteDatabase.CONFLICT_REPLACE);
    }

    private Review readReview(SQLiteDatabase db, int wordId) {
        Cursor c = db.rawQuery("SELECT interval_days,ease,repetitions,lapses FROM reviews WHERE word_id=?", new String[]{String.valueOf(wordId)});
        try { if (c.moveToFirst()) return new Review(c.getInt(0), c.getFloat(1), c.getInt(2), c.getInt(3)); }
        finally { c.close(); }
        return new Review(0, 2.5f, 0, 0);
    }

    private List<WordRecord> readWords(Cursor cursor) {
        List<WordRecord> result = new ArrayList<>();
        try { while (cursor.moveToNext()) result.add(new WordRecord(cursor.getInt(0), cursor.getString(1), cursor.getString(2), cursor.getInt(3))); }
        finally { cursor.close(); }
        return result;
    }

    private String today() { return new SimpleDateFormat("yyyy-MM-dd", Locale.US).format(new Date()); }
    private static final class Review { final int intervalDays; final float ease; final int repetitions; final int lapses; Review(int i, float e, int r, int l) { intervalDays=i; ease=e; repetitions=r; lapses=l; } }
}
