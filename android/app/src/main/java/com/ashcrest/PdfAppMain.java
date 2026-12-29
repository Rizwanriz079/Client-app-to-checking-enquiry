package com.ashcrest;
import android.app.*;
import android.content.*;
import android.os.*;
import android.net.Uri;
import io.flutter.embedding.android.*;
import io.flutter.plugin.common.MethodChannel;
import java.io.OutputStream;

public class PdfAppMain extends Application implements Application.ActivityLifecycleCallbacks {
    public void onCreate() {
        super.onCreate();
        registerActivityLifecycleCallbacks(this);
    }
    public void onActivityResumed(Activity activity) {
        if (!(activity instanceof FlutterActivity)) return;
        new MethodChannel(QuoteMessenger.messenger((FlutterActivity)activity),"ashcrest/document")
            .setMethodCallHandler((call, result) -> {
                if (!"share".equals(call.method)) {result.notImplemented(); return;}
                if (Build.VERSION.SDK_INT < 29) {result.success(false);return;}
                byte[] pdf = (byte[])call.arguments;
                new Thread(() -> {
                    ContentResolver resolver = activity.getContentResolver();
                    Uri item = null;
                    try {
                        ContentValues values = new ContentValues();
                        values.put("_display_name", "Quotation-"+System.currentTimeMillis()+".pdf");
                        values.put("mime_type","application/pdf");
                        values.put("is_pending",Integer.valueOf(1));
                        item = resolver.insert(android.provider.MediaStore.Downloads.EXTERNAL_CONTENT_URI,values);
                        if (item==null) throw new java.io.IOException();
                        try(OutputStream stream = resolver.openOutputStream(item)){stream.write(pdf);}
                        values.clear();
                        values.put("is_pending",Integer.valueOf(0));
                        if(resolver.update(item,values,null,null)!=1) throw new java.io.IOException();
                        Uri saved = item;
                        activity.runOnUiThread(() -> {
                            try {
                                Intent send = new Intent(Intent.ACTION_SEND).setType("application/pdf")
                                    .putExtra(Intent.EXTRA_STREAM,saved).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
                                activity.startActivity(Intent.createChooser(send,"Share quotation"));
                                result.success(true);
                            } catch(Exception e){result.error("share","PDF saved in Downloads",null);}
                        });
                    } catch(Exception e){
                        if(item!=null)try{resolver.delete(item,null,null);}catch(Exception ignored){}
                        activity.runOnUiThread(() -> result.error("save","Cannot save PDF",null));
                    }
                }).start();
            });
    }
    public void onActivityStarted(Activity a){}
    public void onActivityStopped(Activity a){}
    public void onActivityPaused(Activity a){}
    public void onActivityCreated(Activity a,Bundle b){}
    public void onActivitySaveInstanceState(Activity a,Bundle b){}
    public void onActivityDestroyed(Activity a){}
}
