package mg.rakoto.ka7

import android.Manifest
import android.app.Activity
import android.app.RecoverableSecurityException
import android.content.pm.PackageManager
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.MediaStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileNotFoundException
import java.util.UUID
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

/**
 * Rewrites a song of the phone for app/lib/platform/android_tags.dart.
 *
 * - `nativeDir`: where Android unpacked libffmpeg.so and libffprobe.so.
 * - `ask` {uri}: "granted" or "denied". A file of another app needs the
 *   user's OK: Android 11+ MediaStore.createWriteRequest, Android 10 the
 *   question of its RecoverableSecurityException, 7 to 9 the storage
 *   permission. Ka7's own files and folders chosen by the user: granted.
 * - `fetch` {uri, format}: a copy in Ka7's cache, for ffmpeg ("missing").
 * - `store` {uri, path, backup}: the original rewritten from path
 *   ("wt"); on failure put back from backup ("store"); then scanned again.
 */
class TagChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private var waiting: Pair<Uri, MethodChannel.Result>? = null
    private val resolver get() = activity.contentResolver

    init {
        MethodChannel(messenger, "mg.rakoto.ka7/tags").setMethodCallHandler { call, result ->
            when (call.method) {
                "nativeDir" -> result.success(activity.applicationInfo.nativeLibraryDir)
                "ask" -> ask(Uri.parse(call.argument<String>("uri")!!), result)
                "fetch" -> background(result) {
                    fetch(Uri.parse(call.argument<String>("uri")!!), call.argument<String>("format")!!)
                }
                "store" -> background(result) {
                    store(
                        Uri.parse(call.argument<String>("uri")!!),
                        File(call.argument<String>("path")!!),
                        File(call.argument<String>("backup")!!),
                    )
                    null
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun canWrite(uri: Uri): Boolean = try {
        resolver.openFileDescriptor(uri, "rw")?.close()
        true
    } catch (e: SecurityException) {
        android.util.Log.i("Ka7Tags", "cannot write $uri: $e")
        false
    } catch (e: FileNotFoundException) {
        // Gone: fetch says so.
        true
    }

    private fun ask(uri: Uri, result: MethodChannel.Result) {
        if (uri.scheme != "content" || canWrite(uri)) return result.success("granted")
        if (DocumentsContract.isDocumentUri(activity, uri)) return result.success("denied")
        try {
            val sender = when {
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
                    MediaStore.createWriteRequest(resolver, listOf(uri)).intentSender
                Build.VERSION.SDK_INT == Build.VERSION_CODES.Q -> try {
                    resolver.openFileDescriptor(uri, "rw")?.close()
                    return result.success("granted")
                } catch (e: RecoverableSecurityException) {
                    e.userAction.actionIntent.intentSender
                }
                else -> {
                    waiting?.second?.success("denied")
                    waiting = uri to result
                    activity.requestPermissions(
                        arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE),
                        REQUEST,
                    )
                    return
                }
            }
            waiting?.second?.success("denied")
            waiting = uri to result
            @Suppress("DEPRECATION")
            activity.startIntentSenderForResult(sender, REQUEST, null, 0, 0, 0)
        } catch (e: Exception) {
            result.success("denied")
        }
    }

    /** From MainActivity.onActivityResult; true when it was ours. */
    fun onResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != REQUEST) return false
        val (uri, result) = waiting ?: return true
        waiting = null
        val writable = canWrite(uri)
        android.util.Log.i("Ka7Tags", "answer $resultCode for $uri, writable $writable")
        result.success(if (resultCode == Activity.RESULT_OK && writable) "granted" else "denied")
        return true
    }

    /** From MainActivity.onRequestPermissionsResult (Android 7 to 9). */
    fun onPermissionResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST) return false
        val (_, result) = waiting ?: return true
        waiting = null
        val granted = activity.checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) ==
            PackageManager.PERMISSION_GRANTED
        result.success(if (granted) "granted" else "denied")
        return true
    }

    private fun fetch(uri: Uri, format: String): String {
        val folder = File(activity.cacheDir, "tags").apply { mkdirs() }
        val copy = File(folder, "${UUID.randomUUID()}.$format")
        try {
            val input = if (uri.scheme == "content") {
                resolver.openInputStream(uri) ?: throw FileNotFoundException("$uri")
            } else {
                File(uri.path!!).inputStream()
            }
            input.use { from -> copy.outputStream().use { from.copyTo(it) } }
        } catch (e: FileNotFoundException) {
            copy.delete()
            throw Missing(e.message ?: "$uri")
        }
        return copy.path
    }

    private fun store(uri: Uri, path: File, backup: File) {
        fun write(from: File) {
            val output = if (uri.scheme == "content") {
                resolver.openOutputStream(uri, "wt") ?: throw FileNotFoundException("$uri")
            } else {
                File(uri.path!!).outputStream()
            }
            output.use { to -> from.inputStream().use { it.copyTo(to) } }
        }
        try {
            write(path)
        } catch (e: Exception) {
            try {
                write(backup)
            } catch (_: Exception) {
            }
            throw e
        }
        scan(uri)
    }

    /** Tells MediaStore the file changed, so the library reads the new tags. */
    private fun scan(uri: Uri) {
        val file = if (uri.scheme == "content") {
            @Suppress("DEPRECATION")
            resolver.query(uri, arrayOf(MediaStore.MediaColumns.DATA), null, null, null)?.use {
                if (it.moveToFirst()) it.getString(0) else null
            }
        } else {
            uri.path
        } ?: return
        val done = CountDownLatch(1)
        MediaScannerConnection.scanFile(activity, arrayOf(file), null) { _, _ -> done.countDown() }
        done.await(10, TimeUnit.SECONDS)
    }

    private class Missing(message: String) : Exception(message)

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        worker.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Missing) {
                main.post { result.error("missing", e.message, null) }
            } catch (e: Exception) {
                main.post { result.error("store", e.message ?: e.javaClass.simpleName, null) }
            }
        }
    }

    companion object {
        private const val REQUEST = 7302
    }
}
