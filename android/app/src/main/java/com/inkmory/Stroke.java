package com.inkmory;

import android.graphics.PointF;
import java.util.ArrayList;
import java.util.List;

/** A time-ordered stylus stroke. Kept separate from rendering so it can feed ML Kit later. */
public final class Stroke {
    public final List<PointF> points = new ArrayList<>();
    public final List<Float> pressures = new ArrayList<>();

    public Stroke copy() {
        Stroke result = new Stroke();
        for (int i = 0; i < points.size(); i++) {
            PointF p = points.get(i);
            result.points.add(new PointF(p.x, p.y));
            result.pressures.add(pressures.get(i));
        }
        return result;
    }
}
