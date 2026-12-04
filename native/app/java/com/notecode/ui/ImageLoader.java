package com.notecode.ui;

import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.os.Handler;
import android.os.Looper;
import android.widget.ImageView;

import java.io.File;

/** 后台加载本地图片并贴进 ImageView（按最大宽度采样，避免大图 OOM）。 */
public final class ImageLoader {
    private static final Handler MAIN = new Handler(Looper.getMainLooper());

    private ImageLoader() {}

    public static void load(final ImageView view, final File file, final int maxWidthPx) {
        new Thread(new Runnable() {
            @Override
            public void run() {
                final Bitmap bmp = decode(file, maxWidthPx);
                MAIN.post(new Runnable() {
                    @Override
                    public void run() {
                        if (bmp != null) {
                            view.setImageBitmap(bmp);
                            view.setVisibility(ImageView.VISIBLE);
                        }
                    }
                });
            }
        }).start();
    }

    private static Bitmap decode(File file, int maxWidthPx) {
        if (file == null || !file.exists()) return null;
        try {
            BitmapFactory.Options bounds = new BitmapFactory.Options();
            bounds.inJustDecodeBounds = true;
            BitmapFactory.decodeFile(file.getAbsolutePath(), bounds);
            int sample = 1;
            while (bounds.outWidth / sample > maxWidthPx * 2) sample *= 2;
            BitmapFactory.Options opts = new BitmapFactory.Options();
            opts.inSampleSize = sample;
            return BitmapFactory.decodeFile(file.getAbsolutePath(), opts);
        } catch (Throwable e) {
            return null;
        }
    }
}
