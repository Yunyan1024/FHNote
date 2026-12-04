package com.notecode.util;

/**
 * 图片遮挡卡的遮挡框（纯逻辑）：坐标用 0–1 的比例存，跟图片实际像素无关，
 * 换设备、换宽高都不会偏。存取格式 `x,y,w,h`（保留 4 位小数）。
 */
public final class Occlusion {
    public final float x;
    public final float y;
    public final float w;
    public final float h;

    public Occlusion(float x, float y, float w, float h) {
        this.x = clamp(x);
        this.y = clamp(y);
        this.w = clamp(w);
        this.h = clamp(h);
    }

    private static float clamp(float v) {
        return Math.max(0f, Math.min(1f, v));
    }

    /** 由视图坐标归一化（传入起点终点与视图宽高）。 */
    public static Occlusion fromPoints(float x1, float y1, float x2, float y2,
                                       float viewW, float viewH) {
        if (viewW <= 0 || viewH <= 0) return new Occlusion(0, 0, 0, 0);
        float left = Math.min(x1, x2);
        float top = Math.min(y1, y2);
        float right = Math.max(x1, x2);
        float bottom = Math.max(y1, y2);
        return new Occlusion(left / viewW, top / viewH,
                (right - left) / viewW, (bottom - top) / viewH);
    }

    /** 反归一化到视图坐标（left, top, right, bottom）。 */
    public float[] toPixels(float viewW, float viewH) {
        return new float[]{x * viewW, y * viewH, (x + w) * viewW, (y + h) * viewH};
    }

    public String format() {
        return String.format(java.util.Locale.US, "%.4f,%.4f,%.4f,%.4f", x, y, w, h);
    }

    /** 解析 `x,y,w,h`；非法返回 null。 */
    public static Occlusion parse(String text) {
        if (text == null || text.trim().isEmpty()) return null;
        String[] parts = text.split(",");
        if (parts.length != 4) return null;
        try {
            return new Occlusion(Float.parseFloat(parts[0].trim()),
                    Float.parseFloat(parts[1].trim()),
                    Float.parseFloat(parts[2].trim()),
                    Float.parseFloat(parts[3].trim()));
        } catch (NumberFormatException e) {
            return null;
        }
    }

    /** 面积占比（太小视为误触）。 */
    public float area() {
        return w * h;
    }

    public boolean isUsable() {
        return area() > 0.002f;
    }
}
