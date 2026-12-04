package mg.rakoto.ka7

import android.content.ContentValues
import android.content.Context
import android.media.MediaScannerConnection
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.MediaStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * M3U8 playlists for app/lib/platform/android_playlists.dart:
 * `folder` (Music/Playlists as a path), `write` (a playlist file there,
 * seen by every music app; answers where, as the user knows it),
 * `realPaths` (the file path behind each song's address), off the main
 * thread.
 */
class PlaylistChannel(private val context: Context, messenger: BinaryMessenger) {
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()

    init {
        MethodChannel(messenger, "mg.rakoto.ka7/playlists").setMethodCallHandler { call, result ->
            fun later(work: () -> Any?) = worker.execute {
                try {
                    val answer = work()
                    main.post { result.success(answer) }
                } catch (error: Exception) {
                    main.post { result.error("failed", error.message, null) }
                }
            }
            when (call.method) {
                "folder" -> result.success(playlistsDir().absolutePath)
                "write" -> {
                    val name = call.argument<String>("name")
                    val text = call.argument<String>("text")
                    if (name == null || text == null) return@setMethodCallHandler result.notImplemented()
                    later { write(name, text) }
                }
                "realPaths" -> {
                    val locations = call.argument<List<String>>("locations") ?: emptyList()
                    later { realPaths(locations) }
                }
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun playlistsDir() =
        File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC), FOLDER)

    /** Writes [name] in Music/Playlists; the same name of Ka7's is replaced. */
    private fun write(name: String, text: String): String {
        val bytes = text.toByteArray(Charsets.UTF_8)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            // Android 7.1 to 9: the public folder, with the storage permission.
            val dir = playlistsDir().apply { mkdirs() }
            val file = File(dir, name)
            file.writeBytes(bytes)
            MediaScannerConnection.scanFile(context, arrayOf(file.path), arrayOf(MIME), null)
            return "${Environment.DIRECTORY_MUSIC}/$FOLDER/$name"
        }
        val resolver = context.contentResolver
        val files = MediaStore.Files.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val relative = "${Environment.DIRECTORY_MUSIC}/$FOLDER/"
        val existing = resolver.query(
            files,
            arrayOf(MediaStore.MediaColumns._ID),
            "${MediaStore.MediaColumns.RELATIVE_PATH} = ? AND ${MediaStore.MediaColumns.DISPLAY_NAME} = ?",
            arrayOf(relative, name),
            null,
        )?.use { if (it.moveToFirst()) Uri.withAppendedPath(files, it.getLong(0).toString()) else null }
        if (existing != null) {
            try {
                resolver.openOutputStream(existing, "wt")!!.use { it.write(bytes) }
                return relative + name
            } catch (notOurs: SecurityException) {
                // Another app's file of that name: a new one beside it.
            }
        }
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, name)
            put(MediaStore.MediaColumns.MIME_TYPE, MIME)
            put(MediaStore.MediaColumns.RELATIVE_PATH, relative)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }
        val uri = resolver.insert(files, values) ?: error("MediaStore refused $name")
        resolver.openOutputStream(uri, "w")!!.use { it.write(bytes) }
        resolver.update(uri, ContentValues().apply { put(MediaStore.MediaColumns.IS_PENDING, 0) }, null, null)
        val written = resolver.query(uri, arrayOf(MediaStore.MediaColumns.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null } ?: name
        return relative + written
    }

    /** The file path of each address found; others left out. */
    private fun realPaths(locations: List<String>): Map<String, String> {
        val paths = mutableMapOf<String, String>()
        for (location in locations) {
            val path = try {
                realPath(location)
            } catch (error: Exception) {
                null
            }
            if (path != null) paths[location] = path
        }
        return paths
    }

    private fun realPath(location: String): String? {
        if (location.startsWith("/")) return location.takeIf { File(it).exists() }
        val uri = Uri.parse(location)
        return when {
            uri.scheme == "file" -> uri.path?.takeIf { File(it).exists() }
            uri.authority == MediaStore.AUTHORITY -> {
                @Suppress("DEPRECATION")
                val data = MediaStore.MediaColumns.DATA
                context.contentResolver.query(uri, arrayOf(data), null, null, null)
                    ?.use { if (it.moveToFirst()) it.getString(0) else null }
            }
            // A file of a folder picked by the user: "primary:Music/a.mp3",
            // or "1A2B-3C4D:Mozika/a.mp3" on a memory card.
            uri.authority == "com.android.externalstorage.documents" -> {
                val id = DocumentsContract.getDocumentId(uri)
                val volume = id.substringBefore(':')
                val inside = id.substringAfter(':', "")
                @Suppress("DEPRECATION")
                val root = if (volume == "primary") {
                    Environment.getExternalStorageDirectory().absolutePath
                } else {
                    "/storage/$volume"
                }
                "$root/$inside"
            }
            else -> null
        }
    }

    companion object {
        private const val FOLDER = "Playlists"

        /** What Android files as an `.m3u8` playlist. */
        private const val MIME = "application/vnd.apple.mpegurl"
    }
}
