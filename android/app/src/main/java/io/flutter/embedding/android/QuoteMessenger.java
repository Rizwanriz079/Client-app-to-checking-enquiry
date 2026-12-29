package io.flutter.embedding.android;
import io.flutter.plugin.common.BinaryMessenger;
public final class QuoteMessenger {
    public static BinaryMessenger messenger(FlutterActivity activity) {
        return activity.getFlutterEngine().getDartExecutor().getBinaryMessenger();
    }
}
