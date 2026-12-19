package app.jigezhang.personal;

import android.app.KeyguardManager;
import android.content.Intent;
import android.os.Bundle;
import android.view.WindowManager;
import java.io.*;
import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

public class MainActivity extends FlutterActivity {
    private MethodChannel.Result pending;
    private byte[] data;
    @Override public void configureFlutterEngine(FlutterEngine engine){
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(),"personal").setMethodCallHandler((call,r)->{
            if(call.method.equals("openReleases")){
                try {
                    Intent page = new Intent(Intent.ACTION_VIEW, android.net.Uri.parse(
                        "https://github.com/888pppj/Jigezhang/releases/latest"));
                    page.addCategory(Intent.CATEGORY_BROWSABLE);
                    startActivity(page);
                    r.success(true);
                } catch (android.content.ActivityNotFoundException | SecurityException unavailable) {
                    r.success(false);
                }
                return;
            }
            if(call.method.equals("dir")){r.success(getFilesDir().getPath());return;}
            if(call.method.equals("shield")){
                if(Boolean.TRUE.equals(call.arguments))getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
                else getWindow().clearFlags(WindowManager.LayoutParams.FLAG_SECURE);
                r.success(true);return;
            }
            if(pending!=null){r.error("busy","请等待上一次操作完成",null);return;}
            pending=r;
            try{
                if(call.method.equals("unlock")){
                    KeyguardManager k=(KeyguardManager)getSystemService(KEYGUARD_SERVICE);
                    Intent i=k.createConfirmDeviceCredentialIntent("记个账","请验证手机锁屏密码或生物识别");
                    if(i==null)throw new IOException();
                    startActivityForResult(i,3);return;
                }
                boolean save=call.method.equals("save");
                Intent intent=new Intent(save?Intent.ACTION_CREATE_DOCUMENT:Intent.ACTION_OPEN_DOCUMENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType(save?"application/octet-stream":"*/*");
                if(save){intent.putExtra(Intent.EXTRA_TITLE,(String)call.argument("name"));data=call.argument("bytes");}
                startActivityForResult(intent,save?2:1);
            }catch(Exception e){pending=null;data=null;r.error("system","请检查文件管理器或系统锁屏设置",null);}
        });
    }
    @Override protected void onActivityResult(int request,int result,Intent intent){
        if(request<1||request>3||pending==null){super.onActivityResult(request,result,intent);return;}
        MethodChannel.Result out=pending; pending=null;
        final byte[] bytes=data;data=null;
        if(request==3){out.success(result==RESULT_OK);return;}
        if(result!=RESULT_OK||intent==null||intent.getData()==null){out.success(null);return;}
        new Thread(()->{
            try{
                if(request==2){
                    try(OutputStream os=getContentResolver().openOutputStream(intent.getData(),"wt")){os.write(bytes);}
                    runOnUiThread(()->out.success(true));
                }else{
                    try(InputStream is=getContentResolver().openInputStream(intent.getData());ByteArrayOutputStream buf=new ByteArrayOutputStream()){
                        byte[] block=new byte[16384]; int n;
                        while((n=is.read(block))!=-1){if(buf.size()+n>33554432)throw new IOException();buf.write(block,0,n);}
                        byte[] loaded=buf.toByteArray();
                        runOnUiThread(()->out.success(loaded));
                    }
                }
            }catch(Exception e){runOnUiThread(()->out.error("file","文件读写失败或超过32MB",null));}
        }).start();
    }
}
