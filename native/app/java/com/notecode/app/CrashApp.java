package com.notecode.app;

import android.app.Application;
import android.os.Build;

import java.io.File;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/**
 * 兜底：把未捕获异常写到 /sdcard/NoteCode/.notecode-crash.txt（写不进去就写 App 私有目录）。
 *
 * 手搓 APK 没有 logcat 通道，闪退只能靠自报；这个类是第一个跑到的代码，
 * 所以注册在这里而不是 Activity 里。
 */
public class CrashApp extends Application {
    @Override
    public void onCreate() {
        super.onCreate();
        final Thread.UncaughtExceptionHandler prev = Thread.getDefaultUncaughtExceptionHandler();
        Thread.setDefaultUncaughtExceptionHandler(new Thread.UncaughtExceptionHandler() {
            @Override
            public void uncaughtException(Thread t, Throwable e) {
                write(e);
                if (prev != null) prev.uncaughtException(t, e);
            }
        });
    }

    /** 记录下来，返回写到的路径（失败返回 null）。 */
    public static String write(Throwable e) {
        StringWriter sw = new StringWriter();
        PrintWriter pw = new PrintWriter(sw);
        pw.println("when: " + new SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US)
                .format(new Date()));
        pw.println("sdk: " + Build.VERSION.SDK_INT + "  device: " + Build.MODEL);
        e.printStackTrace(pw);
        pw.flush();
        String text = sw.toString();

        String[] candidates = new String[]{
                "/sdcard/NoteCode/.notecode-crash.txt",
                "/sdcard/Download/.notecode-crash.txt",
        };
        for (String path : candidates) {
            try {
                File f = new File(path);
                File parent = f.getParentFile();
                if (parent != null && !parent.exists()) parent.mkdirs();
                PrintWriter out = new PrintWriter(f);
                out.print(text);
                out.close();
                return path;
            } catch (Throwable ignored) {
            }
        }
        return null;
    }
}
