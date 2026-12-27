package com.example.bill_app_me

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: Pair<ByteArray, MethodChannel.Result>? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger,"angel/files").setMethodCallHandler { call, result ->
            if(call.method != "save") result.notImplemented()
            else if(pending != null) result.error("busy","Already saving",null)
            else {
                pending = Pair(call.argument<ByteArray>("bytes")!!, result)
                try {
                    startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type="application/pdf"
                        putExtra(Intent.EXTRA_TITLE,call.argument<String>("name"))
                    },904)
                } catch(e:Exception) {
                    pending=null
                    result.error("picker",e.message,null)
                }
            }
        }
    }
    override fun onActivityResult(requestCode:Int,resultCode:Int,data:Intent?) {
        if(requestCode!=904) { super.onActivityResult(requestCode,resultCode,data);return }
        val (bytes,result)=pending?:return
        pending=null
        val uri=data?.data
        if(uri==null||resultCode!=Activity.RESULT_OK){result.success(false);return}
        Thread {
            try {
                requireNotNull(contentResolver.openOutputStream(uri)).use { it.write(bytes) }
                runOnUiThread { result.success(true) }
            } catch(e:Exception){runOnUiThread { result.error("save",e.message,null) }}
        }.start()
    }
}
