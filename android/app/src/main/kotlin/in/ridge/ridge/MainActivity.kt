package com.ridge.followups

import android.app.Activity
import android.content.Intent
import android.graphics.pdf.PdfDocument
import android.text.StaticLayout
import android.text.TextPaint
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var pick: MethodChannel.Result? = null
    private var quote = ""
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "ridge/icon").setMethodCallHandler { call, result ->
            val names = listOf("Teal", "Black", "White", "Atlantic", "Terracotta")
            val selected = call.arguments as? String
            if (call.method != "set" || selected !in names) {
                result.error("icon", "Unknown launcher icon", null)
                return@setMethodCallHandler
            }
            val pm = packageManager
            try {
                // Enable the replacement first so a launcher entry is always available.
                for (name in names.sortedBy { it != selected }) {
                    val alias = android.content.ComponentName(packageName, "$packageName.Ridge$name")
                    val state = if (name == selected) android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                        else android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                    if (pm.getComponentEnabledSetting(alias) != state) {
                        pm.setComponentEnabledSetting(alias, state, android.content.pm.PackageManager.DONT_KILL_APP)
                    }
                }
                result.success(null)
            } catch (e: Exception) {
                result.error("icon", "Unable to apply launcher icon", null)
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "ridge/media").setMethodCallHandler { call, result ->
            if (pick != null) result.error("busy","Already picking",null)
            else {
                pick = result
                try {
                    startActivityForResult(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        putExtra(Intent.EXTRA_MIME_TYPES, if(call.method=="catalogue") arrayOf("application/pdf","image/jpeg","image/png","image/webp") else if (call.method=="photo") arrayOf("image/jpeg","image/png","image/webp") else arrayOf("image/jpeg","image/png","image/webp","video/mp4"))
                    },6472)
                } catch (e:Exception) {pick=null;result.error("picker","Cannot open picker",null)}
            }
        }
        MethodChannel(engine.dartExecutor.binaryMessenger, "ridge/pdf").setMethodCallHandler { call, result ->
            if (call.method != "save") result.notImplemented()
            else if (pending != null) result.error("busy","Already saving",null)
            else {
                pending = result
                quote = call.arguments as String
                try {
                    startActivityForResult(Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/pdf"
                        putExtra(Intent.EXTRA_TITLE, "Quotation.pdf")
                    }, 6471)
                } catch(e: Exception) { pending = null; result.error("save","Cannot open picker",null) }
            }
        }
    }
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == 6472) {
            val callback = pick ?: return
            pick = null
            val path = data?.data
            if(resultCode != Activity.RESULT_OK || path == null) {callback.success(null);return}
            Thread {
                try {
                    val mime=contentResolver.getType(path)
                    val stream=java.io.ByteArrayOutputStream()
                    requireNotNull(contentResolver.openInputStream(path)).use { input ->
                        val buf=ByteArray(32768)
                        while(true) {
                            val n=input.read(buf)
                            if(n<0)break
                            require(stream.size()+n<=20971520)
                            stream.write(buf,0,n)
                        }
                    }
                    val text = if(mime=="application/pdf" && android.os.Build.VERSION.SDK_INT>=35) runCatching {
                    android.graphics.pdf.PdfRenderer(contentResolver.openFileDescriptor(path,"r")!!).use { pdf ->
                       (0 until minOf(pdf.pageCount,60)).joinToString("\n"){ i->pdf.openPage(i).use{ page->page.textContents.joinToString("\n"){it.text} } }
                    }
                    }.getOrDefault("") else ""
                    runOnUiThread {callback.success(mapOf("mime" to mime,"bytes" to stream.toByteArray(),"text" to text))}
                } catch(e:Exception) {runOnUiThread {callback.error("media","Choose a file up to 20 MB",null)}}
            }.start()
            return
        }
        if (requestCode != 6471) { super.onActivityResult(requestCode,resultCode,data); return }
        val result = pending ?: return
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) { result.success(false); return }
        try {
            val doc=PdfDocument(); try {
                var n = 0
                fun sheet() = doc.startPage(PdfDocument.PageInfo.Builder(595,842,++n).create()).also {
                    it.canvas.drawColor(0xffffffff.toInt())
                    val ink = TextPaint(1).apply { color=0xff00665f.toInt(); textSize=14f; isFakeBoldText=true }
                    it.canvas.drawText("ROOFING    /    QUOTATION",40f,53f,ink)
                    it.canvas.drawLine(40f,68f,555f,68f,ink)
                    ink.textSize=10f
                    it.canvas.drawText("ESTIMATE     /     $n",40f,812f,ink)
                }
                var page = sheet()
                var y = 90f
                quote.lines().forEachIndexed { index, line ->
                    val bold = index == 0 || line.startsWith("Total") || line.startsWith("Estimated total") || line.startsWith("Option")
                    val ink = TextPaint(1).apply {
                        color = if (bold) 0xff00665f.toInt() else 0xff18334a.toInt()
                        textSize = if (bold) 16f else 13f
                        isFakeBoldText = bold
                    }
                    val text = StaticLayout.Builder.obtain(line,0,line.length,ink,510).build()
                    for (i in 0 until text.lineCount) {
                        val top = text.getLineTop(i)
                        val h = text.getLineBottom(i)-top
                        if (y+h>780) { doc.finishPage(page); page=sheet(); y=90f }
                        page.canvas.apply { save(); translate(40f,y-top);clipRect(0,top,515,top+h);text.draw(this);restore() }
                        y+=h+3f
                    }
                }
                doc.finishPage(page)
                requireNotNull(contentResolver.openOutputStream(uri,"wt")).use {doc.writeTo(it)}
            } finally {doc.close()}
            result.success(true)
        } catch(e: Exception) { result.error("pdf","Could not write PDF",null) }
        finally { quote="" }
    }
}
