package com.example.smartbuddy_ro;

import android.app.Activity;
import android.content.Intent;
import android.net.Uri;
import androidx.annotation.NonNull;
import java.io.IOException;
import java.io.OutputStream;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity {
    private static final int SAVE_REPORT = 7031;
    private MethodChannel.Result pending;
    private byte[] document;

    @Override
    public void configureFlutterEngine(@NonNull FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "smartbuddy/reports")
            .setMethodCallHandler((call, result) -> {
                if (call.method.equals("openPrivacyPolicy")) {
                    Uri uri = Uri.parse(call.arguments instanceof String ? (String) call.arguments : "");
                    if (!"https".equals(uri.getScheme()) || uri.getHost() == null) {
                        result.error("policy", "Invalid privacy policy URL.", null);
                        return;
                    }
                    try {
                        startActivity(new Intent(Intent.ACTION_VIEW, uri));
                        result.success(null);
                    } catch (android.content.ActivityNotFoundException e) {
                        result.error("browser", "Browser unavailable.", null);
                    }
                    return;
                }
                boolean csv = call.method.equals("saveCsv");
                if (!csv && !call.method.equals("savePdf")) { result.notImplemented(); return; }
                if (pending != null) { result.error("busy", "A report is already being saved.", null); return; }
                String name = call.argument("name");
                document = call.argument("bytes");
                if (document == null || name == null) { result.error("invalid", "Missing PDF.", null); return; }
                pending = result;
                Intent picker = new Intent(Intent.ACTION_CREATE_DOCUMENT);
                picker.addCategory(Intent.CATEGORY_OPENABLE);
                picker.setType(csv ? "text/csv" : "application/pdf");
                picker.putExtra(Intent.EXTRA_TITLE, name + (csv ? ".csv" : ".pdf"));
                try { startActivityForResult(picker, SAVE_REPORT); }
                catch (RuntimeException e) { pending = null; document = null; result.error("picker", e.getMessage(), null); }
            });
    }

    @Override
    protected void onActivityResult(int code, int status, Intent data) {
        super.onActivityResult(code, status, data);
        if (code != SAVE_REPORT || pending == null) return;
        MethodChannel.Result result = pending;
        byte[] bytes = document;
        pending = null;
        document = null;
        Uri destination = data == null ? null : data.getData();
        if (status != Activity.RESULT_OK || destination == null) { result.success(false); return; }
        new Thread(() -> {
            try (OutputStream out = getContentResolver().openOutputStream(destination, "wt")) {
                if (out == null) throw new IOException("Destination is unavailable.");
                out.write(bytes);
            } catch (Exception e) {
                runOnUiThread(() -> result.error("write", e.getMessage(), null)); return;
            }
            runOnUiThread(() -> result.success(true));
        }).start();
    }
}
