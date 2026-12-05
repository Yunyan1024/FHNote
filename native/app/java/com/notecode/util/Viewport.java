package com.notecode.util;

/**
 * 画布视图适配（纯逻辑，可自测）：把整幅图塞进可视区，算出缩放与平移。
 *
 * 抽成纯函数是为了能离开设备验证 —— 导图「打开像白纸」那次，
 * 一半原因是气泡看不清，另一半是首屏没做适配，图飘在可视区外面。
 */
public final class Viewport {
    /** 适配结果：缩放倍数 + 屏幕像素平移。 */
    public static final class Fit {
        public final float scale;
        public final float panX;
        public final float panY;

        public Fit(float scale, float panX, float panY) {
            this.scale = scale;
            this.panX = panX;
            this.panY = panY;
        }
    }

    /** 缩放下限：再小字就看不清了。 */
    public static final float MIN_SCALE = 0.45f;
    /** 缩放上限：两个节点的图不要撑到糊脸。 */
    public static final float MAX_SCALE = 1.25f;

    private Viewport() {}

    /**
     * 整幅图适配。bounds 是 {minX, minY, maxX, maxY}（节点左上角坐标），
     * 节点自己还有 nodeW × nodeH；视图没测量出来（宽高 0）时返回 null。
     */
    public static Fit fit(double[] bounds, float nodeW, float nodeH,
                          int viewW, int viewH, float pad) {
        if (bounds == null || bounds.length < 4 || viewW <= 0 || viewH <= 0) return null;
        double bw = Math.max(bounds[2] + nodeW - bounds[0], 1);
        double bh = Math.max(bounds[3] + nodeH - bounds[1], 1);
        float usableW = Math.max(1f, viewW - pad * 2);
        float usableH = Math.max(1f, viewH - pad * 2);
        float raw = (float) Math.min(usableW / bw, usableH / bh);
        float scale = Math.max(MIN_SCALE, Math.min(MAX_SCALE, raw));
        float panX = (float) (viewW / 2f - (bounds[0] + bw / 2) * scale);
        float panY = (float) (viewH / 2f - (bounds[1] + bh / 2) * scale);
        return new Fit(scale, panX, panY);
    }
}
