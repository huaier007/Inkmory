package com.inkmory;

import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import java.io.*;
import java.util.*;
import java.util.zip.GZIPInputStream;
import org.json.*;

/** Read-only, packaged ECDICT. All calls run on the bridge's background executor. */
public final class DictionaryStore implements AutoCloseable {
    private final Context context;
    private SQLiteDatabase database;
    public DictionaryStore(Context context) { this.context=context.getApplicationContext(); }
    private synchronized SQLiteDatabase db() throws Exception {
        if(database!=null)return database;
        File file=new File(context.getNoBackupFilesDir(),"ecdict-v1.sqlite");
        if(!file.exists()) {
            File pending=new File(context.getNoBackupFilesDir(),"ecdict-v1.pending");
            try(InputStream source=new GZIPInputStream(context.getAssets().open("dictionary.pack"));OutputStream target=new FileOutputStream(pending)) { byte[] buffer=new byte[65536];int size;while((size=source.read(buffer))!=-1)target.write(buffer,0,size); }
            if(!pending.renameTo(file))throw new IOException("Dictionary installation failed");
        }
        database=SQLiteDatabase.openDatabase(file.getAbsolutePath(),null,SQLiteDatabase.OPEN_READONLY);
        return database;
    }
    public int count() throws Exception { try(Cursor c=db().rawQuery("SELECT COUNT(*) FROM entries",null)){c.moveToFirst();return c.getInt(0);} }
    public Map<String,Object> entry(String word) throws Exception {
        try(Cursor c=db().rawQuery("SELECT data FROM entries WHERE word=? COLLATE NOCASE",new String[]{word})){return c.moveToFirst()?json(new JSONObject(c.getString(0))):null;}
    }
    public Map<String,Object> detail(String word) throws Exception {
        Map<String,Object> data=entry(word);if(data==null)throw new IllegalArgumentException("Word not found: "+word);
        List<Map<String,Object>> lemmas=rows("SELECT DISTINCT e.data FROM lemmas l JOIN entries e ON e.word=l.base WHERE l.form=? COLLATE NOCASE AND l.base<>l.form COLLATE NOCASE LIMIT 12",new String[]{word});
        Map<String,Object> result=new HashMap<>();result.put("entry",data);result.put("lemmas",lemmas);return result;
    }
    public List<Map<String,Object>> search(String query) throws Exception {
        String q=query.trim();if(q.isEmpty())return new ArrayList<>();if(q.length()>100)q=q.substring(0,100);
        LinkedHashMap<String,Map<String,Object>> result=new LinkedHashMap<>();Map<String,Object> exact=entry(q);if(exact!=null)add(result,Collections.singletonList(exact),0);
        add(result,rows("SELECT e.data FROM lemmas l JOIN entries e ON e.word=l.base WHERE l.form=? COLLATE NOCASE AND l.base<>l.form COLLATE NOCASE LIMIT 12",new String[]{q}),1);
        if(q.matches(".*[\\u3400-\\u9fff].*")) add(result,rows("SELECT data FROM entries WHERE translation LIKE ? ESCAPE '\\' LIMIT 12",new String[]{"%"+q.replace("\\","\\\\").replace("%","\\%").replace("_","\\_")+"%"}),4);
        else add(result,rows("SELECT data FROM entries WHERE word>=? COLLATE NOCASE AND word<? COLLATE NOCASE ORDER BY word COLLATE NOCASE LIMIT 12",new String[]{q,q+"\uffff"}),2);
        List<Map<String,Object>> found=new ArrayList<>(result.values());return found.subList(0,Math.min(12,found.size()));
    }
    private void add(Map<String,Map<String,Object>> found,List<Map<String,Object>> entries,int rank){for(Map<String,Object> entry:entries){String key=entry.get("word").toString().toLowerCase(Locale.ROOT);if(found.containsKey(key))continue;Map<String,Object> row=new HashMap<>();row.put("word",entry.get("word"));row.put("entry",entry);row.put("rank",rank);found.put(key,row);}}
    private List<Map<String,Object>> rows(String sql,String[] args) throws Exception {List<Map<String,Object>> result=new ArrayList<>();try(Cursor c=db().rawQuery(sql,args)){while(c.moveToNext())result.add(json(new JSONObject(c.getString(0))));}return result;}
    static Map<String,Object> json(JSONObject object) throws JSONException {Map<String,Object> result=new HashMap<>();Iterator<String> keys=object.keys();while(keys.hasNext()){String key=keys.next();Object value=object.get(key);result.put(key,value==JSONObject.NULL?null:value);}return result;}
    @Override public synchronized void close(){if(database!=null){database.close();database=null;}}
}
