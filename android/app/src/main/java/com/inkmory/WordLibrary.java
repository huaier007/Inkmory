package com.inkmory;

import java.util.Arrays;
import java.util.List;

/** Small offline starter library. Replace this with Room/JSON import in a later phase. */
public final class WordLibrary {
    public static final class Entry {
        public final String word;
        public final String meaning;
        Entry(String word, String meaning) { this.word = word; this.meaning = meaning; }
    }

    private final List<Entry> entries = Arrays.asList(
            new Entry("apple", "\u82f9\u679c"), new Entry("book", "\u4e66\uff0c\u672c\u5b50"),
            new Entry("friend", "\u670b\u53cb"), new Entry("garden", "\u82b1\u56ed"),
            new Entry("happy", "\u5feb\u4e50\u7684"), new Entry("school", "\u5b66\u6821"),
            new Entry("water", "\u6c34"), new Entry("window", "\u7a97\u6237")
    );
    public int size() { return entries.size(); }
    public Entry get(int index) { return entries.get(index); }
    public List<Entry> all() { return entries; }
}
