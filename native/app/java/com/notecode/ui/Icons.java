package com.notecode.ui;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.RectF;
import android.view.View;
import android.widget.LinearLayout;

/**
 * 用 Canvas 画的小图标（书架 / 卡片 / 齿轮）。
 *
 * 为什么不直接用字符：字体里没有这些符号时，用户看到的是一块方块或者
 * 一个跟内容无关的符号（顶部标签以前就是 ▤ ▦ ⚙），自己画至少不会变形。
 */
public final class Icons {
    public static final int SHELF = 0;
    public static final int CARDS = 1;
    public static final int GEAR = 2;

    private Icons() {}

    /** 生成一个 [sizeDp] 见方的图标视图。 */
    public static View of(Context c, int kind, int color, float sizeDp) {
        int px = Math.max(1, Ui.dp(c, sizeDp));
        Glyph g = new Glyph(c, kind, color);
        g.setLayoutParams(new LinearLayout.LayoutParams(px, px));
        return g;
    }

    private static final class Glyph extends View {
        private final int kind;
        private final Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final RectF r = new RectF();

        Glyph(Context c, int kind, int color) {
            super(c);
            this.kind = kind;
            p.setColor(color);
            p.setStyle(Paint.Style.FILL);
        }

        @Override
        protected void onDraw(Canvas cv) {
            float size = Math.min(getWidth(), getHeight());
            if (size <= 0) return;
            cv.save();
            cv.translate((getWidth() - size) / 2f, (getHeight() - size) / 2f);
            cv.scale(size / 24f, size / 24f);
            if (kind == SHELF) {
                drawShelf(cv);
            } else if (kind == CARDS) {
                drawCards(cv);
            } else {
                drawGear(cv);
            }
            cv.restore();
        }

        private void drawShelf(Canvas cv) {
            p.setStyle(Paint.Style.FILL);
            // 外框
            bar(cv, 2.6f, 2.4f, 21.4f, 3.9f);
            bar(cv, 2.6f, 20.1f, 21.4f, 21.6f);
            bar(cv, 2.6f, 2.4f, 3.9f, 21.6f);
            bar(cv, 20.1f, 2.4f, 21.4f, 21.6f);
            // 中间隔板
            bar(cv, 2.6f, 11.4f, 21.4f, 12.9f);
            // 上层：三本竖放 + 两本横叠
            bar(cv, 4.6f, 5.0f, 6.6f, 11.4f);
            bar(cv, 7.0f, 4.2f, 9.0f, 11.4f);
            bar(cv, 9.4f, 5.6f, 11.4f, 11.4f);
            bar(cv, 12.4f, 8.3f, 15.8f, 9.4f);
            bar(cv, 12.6f, 9.8f, 15.6f, 10.9f);
            // 下层
            bar(cv, 4.6f, 13.7f, 6.5f, 20.1f);
            bar(cv, 6.9f, 12.9f, 8.9f, 20.1f);
            bar(cv, 9.3f, 13.9f, 11.2f, 20.1f);
            bar(cv, 11.9f, 16.2f, 15.9f, 17.4f);
            bar(cv, 12.1f, 17.9f, 15.7f, 19.1f);
        }

        private void drawCards(Canvas cv) {
            p.setStyle(Paint.Style.STROKE);
            p.setStrokeWidth(1.7f);
            r.set(3.2f, 4.4f, 20.8f, 19.6f);
            cv.drawRoundRect(r, 2.4f, 2.4f, p);
            p.setStyle(Paint.Style.FILL);
            bar(cv, 6.4f, 8.0f, 17.6f, 9.3f);
            bar(cv, 6.4f, 11.4f, 17.6f, 12.7f);
            bar(cv, 6.4f, 14.8f, 13.0f, 16.1f);
        }

        private void drawGear(Canvas cv) {
            p.setStyle(Paint.Style.FILL);
            cv.save();
            cv.translate(12f, 12f);
            for (int i = 0; i < 8; i++) {
                cv.rotate(45f);
                r.set(-1.5f, -10.6f, 1.5f, -7.2f);
                cv.drawRoundRect(r, 0.8f, 0.8f, p);
            }
            cv.restore();
            p.setStyle(Paint.Style.STROKE);
            p.setStrokeWidth(2.4f);
            cv.drawCircle(12f, 12f, 5.8f, p);
            p.setStyle(Paint.Style.FILL);
        }

        private void bar(Canvas cv, float left, float top, float right, float bottom) {
            r.set(left, top, right, bottom);
            cv.drawRect(r, p);
        }
    }
}
