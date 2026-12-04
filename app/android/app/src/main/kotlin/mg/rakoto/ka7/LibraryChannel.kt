package mg.rakoto.ka7

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * The phone's music for app/lib/platform/android_library.dart:
 * `access` and `request` ("granted" / "denied"), `tracks` (one map per
 * MediaStore song, read off the main thread), `artwork` (an album's
 * cover as bytes, null without one). Without the permission
 * Android 10+ still lists Ka7's own files.
 */
class LibraryChannel(private val activity: Activity, messenger: BinaryMessenger) {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()

    /** Covers on their own threads: a long read of the music never waits for them. */
    private val covers = Executors.newFixedThreadPool(2)

    private var waiting: MethodChannel.Result? = null

    private val permission =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }

    init {
        MethodChannel(messenger, "mg.rakoto.ka7/library").setMethodCallHandler { call, result ->
            when (call.method) {
                "access" -> result.success(state())
                "request" -> request(result)
                "tracks" -> worker.execute {
                    try {
                        val rows = tracks()
                        main.post { result.success(rows) }
                    } catch (error: SecurityException) {
                        main.post { result.error("denied", error.message, null) }
                    }
                }
                "artwork" -> {
                    val address = call.argument<String>("address")
                    val size = call.argument<Int>("size") ?: 512
                    if (address == null) return@setMethodCallHandler result.success(null)
                    covers.execute {
                        val bytes = artwork(Uri.parse(address), size)
                        main.post { result.success(bytes) }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * An album's cover as JPEG or PNG bytes, from its `albumart` address;
     * null when it has none. Android 10+: the album's thumbnail (the
     * `albumart` table is no longer filled there); before, the address read.
     */
    private fun artwork(address: Uri, size: Int): ByteArray? = try {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val album = ContentUris.withAppendedId(
                MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI,
                ContentUris.parseId(address),
            )
            val bitmap = activity.contentResolver.loadThumbnail(
                album,
                android.util.Size(size, size),
                null,
            )
            java.io.ByteArrayOutputStream().use { out ->
                bitmap.compress(android.graphics.Bitmap.CompressFormat.JPEG, 90, out)
                bitmap.recycle()
                out.toByteArray()
            }
        } else {
            activity.contentResolver.openInputStream(address)?.use { it.readBytes() }
        }
    } catch (error: Exception) {
        null // No cover, gone, or not ours to read: the neutral tile.
    }

    private fun granted() =
        activity.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun state() = if (granted()) "granted" else "denied"

    private val prefs get() = activity.getSharedPreferences("ka7_library", Context.MODE_PRIVATE)

    /**
     * The system question; once refused for good (asked before, and Android
     * no longer shows it), Ka7's page in the system settings instead.
     */
    private fun request(result: MethodChannel.Result) {
        if (granted()) return result.success("granted")
        val askedBefore = prefs.getBoolean("asked", false)
        if (askedBefore && !activity.shouldShowRequestPermissionRationale(permission)) {
            activity.startActivity(
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", activity.packageName, null),
                ),
            )
            return result.success("denied")
        }
        waiting?.success(state())
        waiting = result
        prefs.edit().putBoolean("asked", true).apply()
        activity.requestPermissions(arrayOf(permission), REQUEST)
    }

    /** From MainActivity.onRequestPermissionsResult; true when it was ours. */
    fun onPermissionResult(requestCode: Int): Boolean {
        if (requestCode != REQUEST) return false
        waiting?.success(state())
        waiting = null
        return true
    }

    private fun tracks(): List<Map<String, Any?>> {
        val columns = mutableListOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.TRACK,
            MediaStore.Audio.Media.YEAR,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.DATE_ADDED,
        )
        val modern = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
        @Suppress("DEPRECATION")
        columns += if (modern) MediaStore.Audio.Media.RELATIVE_PATH else MediaStore.Audio.Media.DATA
        val songs = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val rows = mutableListOf<Map<String, Any?>>()
        activity.contentResolver.query(
            songs,
            columns.toTypedArray(),
            "${MediaStore.Audio.Media.IS_MUSIC} != 0",
            null,
            null,
        )?.use { cursor ->
            fun text(i: Int) = if (cursor.isNull(i)) null else cursor.getString(i)
            fun number(i: Int) = if (cursor.isNull(i)) null else cursor.getLong(i)
            while (cursor.moveToNext()) {
                val id = cursor.getLong(0)
                val albumId = number(4)
                val place = text(10) ?: ""
                rows += mapOf(
                    "id" to id.toString(),
                    "title" to text(1),
                    "artist" to text(2),
                    "album" to text(3),
                    "track" to number(5)?.toInt(),
                    "year" to number(6)?.toInt(),
                    "durationMs" to number(7)?.toInt(),
                    "name" to (text(8) ?: ""),
                    "location" to ContentUris.withAppendedId(songs, id).toString(),
                    "artwork" to albumId?.takeIf { it > 0 }?.let {
                        ContentUris.withAppendedId(ALBUM_ART, it).toString()
                    },
                    "added" to (number(9) ?: 0L).toInt(),
                    // Where Ka7 files its downloads (MediaStoreChannel).
                    "fromKa7" to (place.startsWith("Music/Ka7/") || place.contains("/Music/Ka7/")),
                )
            }
        }
        return rows
    }

    companion object {
        private const val REQUEST = 7301
        private val ALBUM_ART: Uri = Uri.parse("content://media/external/audio/albumart")
    }
}
