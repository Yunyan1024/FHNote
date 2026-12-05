package com.notecode.ui;

import android.app.Dialog;
import android.graphics.Color;
import android.graphics.drawable.ColorDrawable;
import android.view.Window;
import android.view.WindowManager;

/** 弹层窗口设置：透明背景 + 半透明遮罩（对齐 Flutter 的 barrierColor）。 */
public final class WindowSetup {
    private WindowSetup() {}

    public static void apply(Dialog dialog) {
        Window w = dialog.getWindow();
        if (w == null) return;
        w.setBackgroundDrawable(new ColorDrawable(Color.TRANSPARENT));
        w.addFlags(WindowManager.LayoutParams.FLAG_DIM_BEHIND);
        // API 31+：让弹层背后的内容真的模糊一层（磨砂玻璃），老系统只靠半透明底
        if (android.os.Build.VERSION.SDK_INT >= 31) {
            try {
                w.setBackgroundBlurRadius(Ui.dp(dialog.getContext(), 24));
            } catch (Throwable ignored) {
            }
        }
        WindowManager.LayoutParams lp = w.getAttributes();
        lp.dimAmount = 0.5f;
        w.setAttributes(lp);
        dialog.setCanceledOnTouchOutside(true);
    }
}
