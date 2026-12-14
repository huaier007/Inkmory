package com.inkmory;

import java.io.IOException;
import java.util.List;
import com.tom_roush.pdfbox.text.PDFTextStripper;
import com.tom_roush.pdfbox.text.TextPosition;

/** Preserve column boundaries that ordinary PDFTextStripper merges into a row. */
public final class VocabularyTextStripper extends PDFTextStripper {
    public VocabularyTextStripper() throws IOException { setSortByPosition(true); }
    @Override protected void writeString(String text, List<TextPosition> positions) throws IOException {
        if (positions.isEmpty()) { super.writeString(text, positions); return; }
        StringBuilder row = new StringBuilder();
        TextPosition previous = null;
        for (TextPosition p : positions) {
            if (previous != null) {
                float gap = p.getXDirAdj() - previous.getXDirAdj() - previous.getWidthDirAdj();
                if (gap > Math.max(12f, p.getWidthOfSpace() * 4)) row.append('\n');
                else if (gap > p.getWidthOfSpace() * .5f) row.append(' ');
            }
            row.append(p.getUnicode()); previous = p;
        }
        getOutput().write(row.toString());
    }
}
