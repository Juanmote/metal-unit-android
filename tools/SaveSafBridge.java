package com.juanmote.metalunit;

import android.app.Activity;
import android.app.Fragment;
import android.app.FragmentManager;
import android.content.Intent;
import android.net.Uri;
import com.unity3d.player.UnityPlayer;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.OutputStream;

public class SaveSafBridge extends Fragment {
    private static final String TAG = "MetalUnitSaveSafBridge";
    private static final int REQ_EXPORT = 7501;
    private static final int REQ_IMPORT = 7502;

    private String pendingSourcePath;
    private String pendingDestTempPath;
    private String unityGameObject;

    public static void exportSave(final String sourcePath, final String suggestedName, final String goName) {
        final Activity act = UnityPlayer.currentActivity;
        if (act == null) return;
        act.runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    SaveSafBridge frag = getOrAttach(act);
                    frag.pendingSourcePath = sourcePath;
                    frag.unityGameObject = goName;
                    Intent intent = new Intent(Intent.ACTION_CREATE_DOCUMENT);
                    intent.addCategory(Intent.CATEGORY_OPENABLE);
                    intent.setType("application/octet-stream");
                    intent.putExtra(Intent.EXTRA_TITLE, suggestedName != null ? suggestedName : "metal_unit_save.jly");
                    frag.startActivityForResult(intent, REQ_EXPORT);
                } catch (Exception e) {
                    send(goName, "export_err|" + e.getMessage());
                }
            }
        });
    }

    public static void importSave(final String destTempPath, final String goName) {
        final Activity act = UnityPlayer.currentActivity;
        if (act == null) return;
        act.runOnUiThread(new Runnable() {
            @Override
            public void run() {
                try {
                    SaveSafBridge frag = getOrAttach(act);
                    frag.pendingDestTempPath = destTempPath;
                    frag.unityGameObject = goName;
                    Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                    intent.addCategory(Intent.CATEGORY_OPENABLE);
                    intent.setType("*/*");
                    frag.startActivityForResult(intent, REQ_IMPORT);
                } catch (Exception e) {
                    send(goName, "import_err|" + e.getMessage());
                }
            }
        });
    }

    private static SaveSafBridge getOrAttach(Activity act) {
        FragmentManager fm = act.getFragmentManager();
        Fragment existing = fm.findFragmentByTag(TAG);
        if (existing instanceof SaveSafBridge) {
            return (SaveSafBridge) existing;
        }
        SaveSafBridge frag = new SaveSafBridge();
        fm.beginTransaction().add(frag, TAG).commitAllowingStateLoss();
        fm.executePendingTransactions();
        return frag;
    }

    @Override
    public void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        final String go = unityGameObject != null ? unityGameObject : "PortExtrasRunner";
        if (resultCode != Activity.RESULT_OK || data == null || data.getData() == null) {
            send(go, requestCode == REQ_EXPORT ? "export_cancel|" : "import_cancel|");
            return;
        }
        final Uri uri = data.getData();
        final Activity act = getActivity();
        if (act == null) return;

        if (requestCode == REQ_EXPORT) {
            try {
                File src = new File(pendingSourcePath);
                if (!src.exists()) {
                    send(go, "export_err|No save file found");
                    return;
                }
                InputStream in = new FileInputStream(src);
                OutputStream out = act.getContentResolver().openOutputStream(uri, "w");
                if (out == null) {
                    in.close();
                    send(go, "export_err|Cannot open output stream");
                    return;
                }
                copyStream(in, out);
                in.close();
                out.flush();
                out.close();
                send(go, "export_ok|");
            } catch (Exception e) {
                send(go, "export_err|" + e.getMessage());
            }
        } else if (requestCode == REQ_IMPORT) {
            try {
                InputStream in = act.getContentResolver().openInputStream(uri);
                if (in == null) {
                    send(go, "import_err|Cannot open input stream");
                    return;
                }
                File dst = new File(pendingDestTempPath);
                if (dst.getParentFile() != null) dst.getParentFile().mkdirs();
                OutputStream out = new FileOutputStream(dst);
                copyStream(in, out);
                in.close();
                out.flush();
                out.close();
                send(go, "import_ok|" + pendingDestTempPath);
            } catch (Exception e) {
                send(go, "import_err|" + e.getMessage());
            }
        }
    }

    private static void copyStream(InputStream in, OutputStream out) throws Exception {
        byte[] buf = new byte[16384];
        int n;
        while ((n = in.read(buf)) > 0) {
            out.write(buf, 0, n);
        }
    }

    private static void send(String goName, String msg) {
        try {
            UnityPlayer.UnitySendMessage(goName, "OnSafCallback", msg != null ? msg : "");
        } catch (Throwable ignored) {
        }
    }
}
