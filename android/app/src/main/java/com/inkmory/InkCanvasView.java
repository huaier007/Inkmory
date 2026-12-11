package com.inkmory;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.PointF;
import android.util.AttributeSet;
import android.view.MotionEvent;
import android.view.View;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.List;

public final class InkCanvasView extends View {
    public interface ChangeListener { void onInkChanged(); }
    private final List<Stroke> strokes = new ArrayList<>();
    private final Deque<List<Stroke>> undo = new ArrayDeque<>();
    private final Paint ink = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint paper = new Paint(Paint.ANTI_ALIAS_FLAG);
    private Stroke current;
    private boolean eraser;
    private ChangeListener listener;
    private float eraserRadius;
    private int activePointer=-1;
    private boolean erasingStroke;

    public InkCanvasView(Context context, AttributeSet attrs) { super(context, attrs); init(); }
    public InkCanvasView(Context context) { super(context); init(); }

    private void init() {
        setBackgroundColor(Color.rgb(255, 252, 247));
        ink.setColor(Color.rgb(30, 38, 43));
        ink.setStyle(Paint.Style.STROKE);
        ink.setStrokeCap(Paint.Cap.ROUND);
        ink.setStrokeJoin(Paint.Join.ROUND);
        paper.setColor(Color.rgb(224, 216, 204));
        eraserRadius = 28f * getResources().getDisplayMetrics().density;
        setFocusable(true);
    }

    public void setChangeListener(ChangeListener listener) { this.listener = listener; }
    public void setColors(int background,int foreground,int grid){setBackgroundColor(background);ink.setColor(foreground);paper.setColor(grid);invalidate();}
    public void setEraser(boolean enabled) { eraser = enabled; invalidate(); }
    public boolean isEraser() { return eraser; }
    public boolean canUndo() { return !undo.isEmpty(); }
    public List<Stroke> getStrokes() { return strokes; }

    private boolean isStylus(MotionEvent event) {
        return event.getToolType(0) == MotionEvent.TOOL_TYPE_STYLUS
                || event.getToolType(0) == MotionEvent.TOOL_TYPE_ERASER;
    }

    @Override protected void onDraw(Canvas canvas) {
        super.onDraw(canvas);
        float grid = 48f * getResources().getDisplayMetrics().density;
        paper.setStrokeWidth(1f);
        for (float y = grid; y < getHeight(); y += grid) canvas.drawLine(0, y, getWidth(), y, paper);
        for (Stroke stroke : strokes) drawStroke(canvas, stroke);
        if (current != null) drawStroke(canvas, current);
    }

    private void drawStroke(Canvas canvas, Stroke stroke) {
        if (stroke.points.isEmpty()) return;
        if (stroke.points.size() == 1) {
            PointF p = stroke.points.get(0);
            ink.setStyle(Paint.Style.FILL); canvas.drawCircle(p.x, p.y, widthAt(stroke, 0) / 2, ink); ink.setStyle(Paint.Style.STROKE);
            return;
        }
        for (int i = 1; i < stroke.points.size(); i++) {
            PointF a = stroke.points.get(i - 1), b = stroke.points.get(i);
            ink.setStrokeWidth((widthAt(stroke, i - 1) + widthAt(stroke, i)) / 2f);
            canvas.drawLine(a.x, a.y, b.x, b.y, ink);
        }
    }

    private float widthAt(Stroke stroke, int index) {
        float pressure = stroke.pressures.get(index);
        return 2.2f * getResources().getDisplayMetrics().density * (0.65f + pressure * 0.9f);
    }

    @Override public boolean onTouchEvent(MotionEvent event) {
        int action=event.getActionMasked(),index=event.getActionIndex();
        if(action==MotionEvent.ACTION_DOWN||action==MotionEvent.ACTION_POINTER_DOWN){
            int tool=event.getToolType(index);
            if(activePointer!=-1||(tool!=MotionEvent.TOOL_TYPE_STYLUS&&tool!=MotionEvent.TOOL_TYPE_ERASER))return true;
            activePointer=event.getPointerId(index);erasingStroke=eraser||tool==MotionEvent.TOOL_TYPE_ERASER;
            getParent().requestDisallowInterceptTouchEvent(true);
            if(erasingStroke){saveUndo();removeAt(event.getX(index),event.getY(index));notifyChanged();}
            else{current=new Stroke();addSample(event.getX(index),event.getY(index),event.getPressure(index));}
        }else if(action==MotionEvent.ACTION_MOVE&&activePointer!=-1){
            index=event.findPointerIndex(activePointer);if(index<0)return true;
            for(int h=0;h<event.getHistorySize();h++){float x=event.getHistoricalX(index,h),y=event.getHistoricalY(index,h);if(erasingStroke)removeAt(x,y);else addSample(x,y,event.getHistoricalPressure(index,h));}
            if(erasingStroke){removeAt(event.getX(index),event.getY(index));notifyChanged();}else addSample(event.getX(index),event.getY(index),event.getPressure(index));
        }else if((action==MotionEvent.ACTION_UP||action==MotionEvent.ACTION_POINTER_UP)&&event.getPointerId(index)==activePointer){
            if(current!=null){addSample(event.getX(index),event.getY(index),event.getPressure(index));saveUndo();strokes.add(current);current=null;notifyChanged();}
            activePointer=-1;erasingStroke=false;getParent().requestDisallowInterceptTouchEvent(false);performClick();
        }else if(action==MotionEvent.ACTION_CANCEL){current=null;activePointer=-1;erasingStroke=false;getParent().requestDisallowInterceptTouchEvent(false);}
        invalidate();
        return true;
    }

    @Override public boolean performClick(){super.performClick();return true;}
    private void addSample(float x,float y,float pressure){if(current==null)return;current.points.add(new PointF(x,y));current.pressures.add(Math.max(.05f,Math.min(1f,pressure)));}

    private void addPoint(MotionEvent event) {
        float pressure = Math.max(0.05f, Math.min(1f, event.getPressure()));
        current.points.add(new PointF(event.getX(), event.getY())); current.pressures.add(pressure);
    }

    private void removeAt(float x, float y) {
        for (int i = strokes.size() - 1; i >= 0; i--) {
            Stroke s = strokes.get(i);
            for (PointF p : s.points) if (Math.hypot(p.x - x, p.y - y) <= eraserRadius) { strokes.remove(i); break; }
        }
    }

    private void saveUndo() { undo.push(copyStrokes(strokes));if(undo.size()>80)undo.removeLast(); }
    public void undo() { if (!undo.isEmpty()) { strokes.clear(); strokes.addAll(undo.pop()); invalidate(); notifyChanged(); } }
    public void clearInk() { if (strokes.isEmpty()) return; saveUndo(); strokes.clear(); invalidate(); notifyChanged(); }
    public void loadStrokes(List<Stroke> loaded) { strokes.clear(); strokes.addAll(copyStrokes(loaded)); undo.clear(); invalidate(); }
    private List<Stroke> copyStrokes(List<Stroke> source) { List<Stroke> result = new ArrayList<>(); for (Stroke s : source) result.add(s.copy()); return result; }
    private void notifyChanged() { if (listener != null) listener.onInkChanged(); }
}
