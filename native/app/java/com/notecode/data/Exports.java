package com.notecode.data;

import java.io.File;
import java.io.FileOutputStream;
import java.io.OutputStreamWriter;
import java.nio.charset.Charset;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

/** 导出落地（手搓构建下 Activity 不许拼路径，统一走这里）。 */
public final class Exports {
    private Exports() {}

    public static File target() {
        String stamp = new SimpleDateFormat("yyyy-MM-dd-HHmm", Locale.US).format(new Date());
        return new File("/sdcard/Download/notecode-export-" + stamp + ".json");
    }

    public static void write(File file, String text) throws Exception {
        OutputStreamWriter w = new OutputStreamWriter(
                new FileOutputStream(file), Charset.forName("UTF-8"));
        try {
            w.write(text);
        } finally {
            w.close();
        }
    }
}
