package com.inkmory;
import android.content.*;
import android.database.Cursor;
import android.database.sqlite.*;
/** Atomic SQLite checkpoint for the Flutter learning model; keeps the old DB untouched. */
final class AppStateStore extends SQLiteOpenHelper {
 AppStateStore(Context context){super(context,"inkmory_state.sqlite",null,1);}
 public void onCreate(SQLiteDatabase db){db.execSQL("CREATE TABLE state(id INTEGER PRIMARY KEY CHECK(id=1),payload TEXT NOT NULL,updated_at INTEGER NOT NULL)");}
 public void onUpgrade(SQLiteDatabase db,int oldVersion,int newVersion){}
 String load(){try(Cursor c=getReadableDatabase().rawQuery("SELECT payload FROM state WHERE id=1",null)){return c.moveToFirst()?c.getString(0):null;}}
 void save(String state){ContentValues values=new ContentValues();values.put("id",1);values.put("payload",state);values.put("updated_at",System.currentTimeMillis());getWritableDatabase().insertWithOnConflict("state",null,values,SQLiteDatabase.CONFLICT_REPLACE);}
}
