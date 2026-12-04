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
    private boolean enabled;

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
        if (!on) {
            points.clear();
            invalidate();
        }
    }

    boolean isLaserOn() {
        return enabled;
    }

    @Override
    protected void onDraw(Canvas c) {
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

    @Override
    public boolean onTouchEvent(MotionEvent e) {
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
