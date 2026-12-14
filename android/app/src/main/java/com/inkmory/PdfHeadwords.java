package com.inkmory;
import java.util.*;
import java.util.regex.*;
/** Oxford-style headwords are delimited by part-of-speech markers, not rows. */
public final class PdfHeadwords {
    private static final Pattern ENTRY = Pattern.compile("(?<![A-Za-z])([A-Za-z][A-Za-z'-]*(?:[ \\u00a0]+[a-z][a-z'-]*){0,2})(?:[ \\u00a0]+\\([^)]*\\))?[ \\u00a0]+(?:n|v|adj|adv|prep|conj|pron|det|exclam|auxiliary|modal|number|ordinal|indefinite article|definite article)(?=[., /\\s])");
    private static final Pattern FIRST = Pattern.compile("^\\s*(?:[0-9]+[.)]?\\s*)?([A-Za-z][A-Za-z'-]*)\\b");
    public static Set<String> extract(String text) {
        Set<String> words = new LinkedHashSet<>();
        Matcher entries = ENTRY.matcher(text);
        while(entries.find()) {
            String head = entries.group(1).replace('\u00a0',' ').toLowerCase(Locale.ROOT).replaceFirst(" (?:modal|auxiliary)$", "");
            words.add(head);
            // The first entry is printed as 'a, an indefinite article'.
            if(head.equals("an") && entries.start()>1 && text.substring(Math.max(0,entries.start()-4), entries.start()).matches("(?s).*a,\\s*")) words.add("a");
        }
        if(words.size()<10) for(String line:text.split("\\r?\\n")) { Matcher m=FIRST.matcher(line);if(m.find()) words.add(m.group(1).toLowerCase(Locale.ROOT)); }
        return words;
    }
}
