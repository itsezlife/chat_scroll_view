package dev.itsezlife.chat

import android.content.Context
import android.media.RingtoneManager
import android.net.Uri
import android.os.Handler
import android.os.Looper
import androidx.core.content.FileProvider
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/// The notification tones the device has, a copy of one for the app's own
/// player, and a name for the app's own files the system can play. Read off the main thread: both ask the media provider.
internal class SystemTones(private val context: Context) : MethodChannel.MethodCallHandler {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val work: () -> Any? = when (call.method) {
            "list" -> ::list
            "copy" -> { -> copy(Uri.parse(call.arguments as String)) }
            "name" -> { -> name(File(call.arguments as String)) }
            else -> return result.notImplemented()
        }
        worker.execute {
            val answer = runCatching(work)
            main.post {
                answer.fold(
                    { result.success(it) },
                    { result.error("tones", it.message, null) },
                )
            }
        }
    }

    private fun list(): List<Map<String, String>> {
        val manager = RingtoneManager(context)
        manager.setType(RingtoneManager.TYPE_NOTIFICATION)
        val tones = mutableListOf<Map<String, String>>()
        val cursor = manager.cursor
        while (cursor.moveToNext()) {
            val tone = mutableMapOf(
                "uri" to manager.getRingtoneUri(cursor.position).toString(),
                "title" to cursor.getString(RingtoneManager.TITLE_COLUMN_INDEX).orEmpty(),
            )
            // One heard before has its copy still.
            copyOf(tone.getValue("uri")).takeIf { it.length() > 0 }?.let { tone["path"] = it.path }
            tones.add(tone)
        }
        return tones
    }

    /// The added tone's [file] as a content URI: the system plays a channel's
    /// sound in a process of its own, which may not open the app's files.
    private fun name(file: File): String = FileProvider
        .getUriForFile(context, "${context.packageName}.tones", file)
        .toString()

    private fun copyOf(uri: String) =
        File(File(context.cacheDir, "tones"), Integer.toHexString(uri.hashCode()))

    private fun copy(uri: Uri): String {
        val file = copyOf(uri.toString())
        if (file.length() > 0) return file.path
        file.parentFile?.mkdirs()
        val part = File(file.path + ".part")
        context.contentResolver.openInputStream(uri).use { from ->
            checkNotNull(from) { "no such tone" }
            part.outputStream().use(from::copyTo)
        }
        check(part.renameTo(file)) { "not kept" }
        return file.path
    }
}

/// A provider of its own class: two of one class, a plugin's and the app's,
/// cannot stand in one manifest.
internal class ToneFileProvider : FileProvider()
