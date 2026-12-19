package app.jigezhang.personal;

import android.app.Activity;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import androidx.core.content.FileProvider;
import java.io.File;
import java.util.Arrays;
import io.flutter.plugin.common.MethodChannel;

final class UpdateInstaller {
    private static Signature[] signers(PackageInfo info) {
        if (Build.VERSION.SDK_INT >= 28) return info.signingInfo.getApkContentsSigners();
        return info.signatures;
    }

    private static long code(PackageInfo info) {
        return Build.VERSION.SDK_INT >= 28 ? info.getLongVersionCode() : info.versionCode;
    }

    static void open(Activity activity, String digest, String version, MethodChannel.Result result) {
        if (digest == null || !digest.matches("[a-f0-9]{64}")) {
            result.error("invalid", null, null);
            return;
        }
        File apk = new File(activity.getFilesDir(), "updates/" + digest + ".apk");
        PackageManager pm = activity.getPackageManager();
        String id = activity.getPackageName();
        new Thread(() -> {
            try {
                int flags = Build.VERSION.SDK_INT >= 28
                        ? PackageManager.GET_SIGNING_CERTIFICATES : PackageManager.GET_SIGNATURES;
                PackageInfo installed = pm.getPackageInfo(id, flags);
                PackageInfo candidate = pm.getPackageArchiveInfo(apk.getPath(), flags);
                if (candidate == null || !id.equals(candidate.packageName)
                        || !version.equals(candidate.versionName) || code(candidate) <= code(installed)
                        || signers(installed).length == 0
                        || !Arrays.equals(signers(installed), signers(candidate))) {
                    throw new SecurityException();
                }
            } catch (Exception invalid) {
                activity.runOnUiThread(() -> result.error("invalid", null, null));
                return;
            }
            activity.runOnUiThread(() -> {
                try {
                    if (activity.isFinishing() || activity.isDestroyed() || !activity.hasWindowFocus()) {
                        result.success(false);
                        return;
                    }
                    if (Build.VERSION.SDK_INT >= 26 && !pm.canRequestPackageInstalls()) {
                        activity.startActivity(new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:" + id)));
                        result.success(false);
                        return;
                    }
                    Uri uri = FileProvider.getUriForFile(activity, id + ".updates", apk);
                    Intent intent = new Intent(Intent.ACTION_VIEW)
                            .setDataAndType(uri, "application/vnd.android.package-archive")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                    activity.startActivity(intent);
                    result.success(true);
                } catch (RuntimeException unavailable) {
                    result.error("installer", null, null);
                }
            });
        }).start();
    }
}
