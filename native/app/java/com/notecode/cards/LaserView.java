package com.notecode.cards;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.view.MotionEvent;
import android.view.View;

import com.notecode.ui.Ui;

import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;

/** 复习页激光笔：按住出光点，轨迹 2 秒淡出（与 Flutter 版 F-47 行为一致）。 */
final class LaserView extends View {
    private static final long LIFE_MS = 2000;
    private static final long FADE_MS = 900;

    private final Paint dot = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final Paint halo = new Paint(Paint.ANTI_ALIAS_FLAG);
    private final List<Point> points = new ArrayList<Point>();
    private final List<Stroke> strokes = new ArrayList<Stroke>();
    private boolean enabled;
    private boolean penOn;
    private float penWidthDp = 3f;
    private Stroke current;

    /** 一笔（一串点 + 线宽），翻到下一张卡时清掉。 */
    private static final class Stroke {
        final List<float[]> pts = new ArrayList<float[]>();
        final float widthDp;

        Stroke(float widthDp) {
            this.widthDp = widthDp;
        }
    }

    /** 一个光点（屏幕坐标 + 时间戳）。 */
    private static final class Point {
        final float x;
        final float y;
        final long at;

        Point(float x, float y, long at) {
            this.x = x;
            this.y = y;
            this.at = at;
        }
    }

    LaserView(Context c) {
        super(c);
        dot.setColor(Ui.ACCENT2);
        halo.setColor(Ui.ACCENT);
        halo.setAlpha(70);
    }

    void setLaserOn(boolean on) {
        enabled = on;
        if (on) penOn = false;
        if (!on) {
            points.clear();
            invalidate();
        }
    }

    boolean isLaserOn() {
        return enabled;
    }

    /** 写字笔：画的线留在卡面上，直到翻下一页。 */
    void setPenOn(boolean on) {
        penOn = on;
        if (on) {
            enabled = false;
            points.clear();
        }
    }

    boolean isPenOn() {
        return penOn;
    }

    void setPenWidthDp(float dp) {
        penWidthDp = Math.max(1f, Math.min(12f, dp));
        invalidate();
    }

    float penWidthDp() {
        return penWidthDp;
    }

    /** 翻卡时清空笔画。 */
    void clearStrokes() {
        strokes.clear();
        current = null;
        invalidate();
    }

    boolean hasStrokes() {
        return !strokes.isEmpty();
    }

    private boolean onPenTouch(MotionEvent e) {
        switch (e.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
                current = new Stroke(penWidthDp);
                current.pts.add(new float[] {e.getX(), e.getY()});
                strokes.add(current);
                invalidate();
                return true;
            case MotionEvent.ACTION_MOVE:
                if (current != null) {
                    current.pts.add(new float[] {e.getX(), e.getY()});
                    invalidate();
                }
                return true;
            case MotionEvent.ACTION_UP:
            case MotionEvent.ACTION_CANCEL:
                current = null;
                return true;
            default:
                return false;
        }
    }

    @Override
    protected void onDraw(Canvas c) {
        drawStrokes(c);
        long now = System.currentTimeMillis();
        Iterator<Point> it = points.iterator();
        while (it.hasNext()) {
            Point p = it.next();
            long age = now - p.at;
            if (age > LIFE_MS) {
                it.remove();
                continue;
            }
            float alpha = age < LIFE_MS - FADE_MS ? 1f
                    : 1f - (age - (LIFE_MS - FADE_MS)) / (float) FADE_MS;
            halo.setAlpha((int) (70 * alpha));
            dot.setAlpha((int) (255 * alpha));
            c.drawCircle(p.x, p.y, Ui.dp(getContext(), 12), halo);
            c.drawCircle(p.x, p.y, Ui.dp(getContext(), 4), dot);
        }
        if (!points.isEmpty()) postInvalidateOnAnimation();
    }

    private void drawStrokes(Canvas c) {
        if (strokes.isEmpty()) return;
        Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        p.setStyle(Paint.Style.STROKE);
        p.setStrokeCap(Paint.Cap.ROUND);
        p.setStrokeJoin(Paint.Join.ROUND);
        p.setColor(Ui.ACCENT2);
        for (Stroke s : strokes) {
            p.setStrokeWidth(Ui.dp(getContext(), s.widthDp));
            if (s.pts.size() == 1) {
                float[] only = s.pts.get(0);
                c.drawPoint(only[0], only[1], p);
                continue;
            }
            for (int i = 1; i < s.pts.size(); i++) {
                float[] a = s.pts.get(i - 1);
                float[] b = s.pts.get(i);
                c.drawLine(a[0], a[1], b[0], b[1], p);
            }
        }
    }

    @Override
    public boolean onTouchEvent(MotionEvent e) {
        if (penOn) return onPenTouch(e);
        if (!enabled) return false;
        switch (e.getActionMasked()) {
            case MotionEvent.ACTION_DOWN:
            case MotionEvent.ACTION_MOVE:
                points.add(new Point(e.getX(), e.getY(), System.currentTimeMillis()));
                invalidate();
                return true;
            default:
                return false;
        }
    }
}
