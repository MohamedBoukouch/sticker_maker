package com.example.sticker_maker

import android.content.ContentProvider
import android.graphics.BitmapFactory
import android.content.ContentResolver
import android.content.ContentValues
import android.content.UriMatcher
import android.content.res.AssetFileDescriptor
import android.database.Cursor
import android.database.MatrixCursor
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.util.Log
import java.io.File

/**
 * WhatsApp Sticker API provider.
 *
 * The bundled static sample pack is served from APK assets (assets/1).
 * User-created static and animated stickers are served from filesDir.
 * A pack is advertised only when its tray and at least three sticker files
 * are available, matching WhatsApp's pack validator.
 */
class StickerContentProvider : ContentProvider() {
    companion object {
        const val AUTHORITY = "aitdaoud.tasticker.application.stickercontentprovider"
        const val PACK_ID = "stickerly"
        const val PACK_NAME = "TaStickers"
        const val PACK_DIR = "stickerly_pack"
        const val ANIMATED_PACK_ID = "stickerly_animated"
        const val ANIMATED_PACK_NAME = "TaStickers Animated"
        const val ANIMATED_PACK_DIR = "stickerly_animated_pack"

        private const val PACK_PUBLISHER = "TaStickers"
        private const val TRAY_FILE = "tray_Cuppy.png"
        private const val TRAY_ASSET = "1/tray_Cuppy.png"
        private const val ASSET_DIR = "1"
        private const val METADATA = "metadata"
        private const val STICKERS = "stickers"
        private const val STICKERS_ASSET = "stickers_asset"
        private const val METADATA_CODE = 1
        private const val SINGLE_METADATA_CODE = 2
        private const val STICKERS_CODE = 3
        private const val STICKER_ASSET_CODE = 4
        private const val TRAY_ASSET_CODE = 5
        private val MATCHER = UriMatcher(UriMatcher.NO_MATCH)

        val AUTHORITY_URI: Uri = Uri.Builder()
            .scheme(ContentResolver.SCHEME_CONTENT)
            .authority(AUTHORITY)
            .appendPath(METADATA)
            .build()

        fun dirForPack(packId: String?): String =
            if (packId == ANIMATED_PACK_ID) ANIMATED_PACK_DIR else PACK_DIR

        fun isAnimatedPack(packId: String?): Boolean = packId == ANIMATED_PACK_ID
    }

    private data class Pack(val id: String, val name: String, val animated: Boolean)

    private fun packDir(packId: String): File = File(requireNotNull(context).filesDir, dirForPack(packId))

    override fun onCreate(): Boolean {
        val ctx = requireNotNull(context)
        check(AUTHORITY.startsWith(ctx.packageName)) {
            "Sticker provider authority must start with application package ${ctx.packageName}"
        }
        MATCHER.addURI(AUTHORITY, METADATA, METADATA_CODE)
        MATCHER.addURI(AUTHORITY, "$METADATA/*", SINGLE_METADATA_CODE)
        MATCHER.addURI(AUTHORITY, "$STICKERS/*", STICKERS_CODE)
        MATCHER.addURI(AUTHORITY, "$STICKERS_ASSET/*/*", STICKER_ASSET_CODE)
        return true
    }

    private fun bundledStaticFiles(): List<String> = try {
        requireNotNull(context).assets.list(ASSET_DIR)
            .orEmpty()
            .filter { it.endsWith(".webp", true) }
            .filter { name ->
                try {
                    val bytes = requireNotNull(context).assets.open("$ASSET_DIR/$name").use { it.readBytes() }
                    if (bytes.size !in 30..(100 * 1024)) return@filter false
                    val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                    BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
                    options.outWidth == 512 && options.outHeight == 512 &&
                        String(bytes, 0, 4, Charsets.US_ASCII) == "RIFF" &&
                        String(bytes, 8, 4, Charsets.US_ASCII) == "WEBP"
                } catch (_: Exception) { false }
            }
            .sorted()
    } catch (e: Exception) {
        Log.e("WA_STICKER", "Unable to list bundled sticker assets", e)
        emptyList()
    }

    private fun dynamicFiles(packId: String): List<File> =
        packDir(packId).listFiles { f -> f.isFile && f.extension.equals("webp", true) }
            ?.filter { isValidStickerFile(it, packId == ANIMATED_PACK_ID) }
            ?.sortedBy { it.name }
            ?: emptyList()

    private fun isValidStickerFile(file: File, animated: Boolean): Boolean {
        return try {
        val limit = if (animated) 500 * 1024L else 100 * 1024L
        if (!file.isFile || file.length() !in 30L..limit) return false
        val bytes = file.readBytes()
        if (String(bytes, 0, 4, Charsets.US_ASCII) != "RIFF" ||
            String(bytes, 8, 4, Charsets.US_ASCII) != "WEBP") return false
        if (!animated) {
            val opts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size, opts)
            return opts.outWidth == 512 && opts.outHeight == 512
        }
        fun u24(i: Int) = (bytes[i].toLong() and 255) or
            ((bytes[i + 1].toLong() and 255) shl 8) or
            ((bytes[i + 2].toLong() and 255) shl 16)
        fun u32(i: Int) = (bytes[i].toLong() and 255) or
            ((bytes[i + 1].toLong() and 255) shl 8) or
            ((bytes[i + 2].toLong() and 255) shl 16) or
            ((bytes[i + 3].toLong() and 255) shl 24)
        if (u32(4) != bytes.size.toLong() - 8L) return false
        var offset = 12
        var vp8x = false
        var anim = false
        var animationFlag = false
        var width = 0L
        var height = 0L
        var frames = 0
        var totalDuration = 0L
        var minDuration = Long.MAX_VALUE
        while (offset + 8 <= bytes.size) {
            val tag = String(bytes, offset, 4, Charsets.US_ASCII)
            val chunkSize = u32(offset + 4)
            val data = offset + 8
            if (chunkSize < 0 || data.toLong() + chunkSize > bytes.size) return false
            when (tag) {
                "VP8X" -> {
                    if (chunkSize < 10) return false
                    vp8x = true
                    animationFlag = (bytes[data].toInt() and 0x02) != 0
                    width = u24(data + 4) + 1
                    height = u24(data + 7) + 1
                }
                "ANIM" -> anim = true
                "ANMF" -> {
                    if (chunkSize < 16) return false
                    val frameDuration = u24(data + 12)
                    frames++
                    totalDuration += frameDuration
                    minDuration = minOf(minDuration, frameDuration)
                }
            }
            offset = data + chunkSize.toInt() + (chunkSize.toInt() and 1)
        }
        vp8x && anim && animationFlag && frames >= 2 &&
            width == 512L && height == 512L &&
            minDuration >= 8L && totalDuration in 1L..10_000L
    } catch (e: Exception) {
        Log.w("WA_STICKER", "Rejecting invalid sticker file ${file.name}", e)
        false
        }
    }

    private fun stickerNames(packId: String): List<String> {
        val dynamic = dynamicFiles(packId).map { it.name }
        return if (packId == PACK_ID) (bundledStaticFiles() + dynamic).distinct() else dynamic
    }

    private fun trayIsReady(): Boolean {
        return try {
        val bytes = requireNotNull(context).assets.open(TRAY_ASSET).use { it.readBytes() }
        if (bytes.size > 50 * 1024) return false
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeByteArray(bytes, 0, bytes.size, options)
        options.outWidth == 96 && options.outHeight == 96
    } catch (e: Exception) {
        Log.e("WA_STICKER", "Bundled tray icon unavailable: $TRAY_ASSET", e)
        false
        }
    }

    private fun availablePacks(): List<Pack> {
        if (!trayIsReady()) return emptyList()
        val packs = mutableListOf<Pack>()
        val staticCount = stickerNames(PACK_ID).size
        if (staticCount in 3..30) packs += Pack(PACK_ID, PACK_NAME, false)
        val animatedCount = stickerNames(ANIMATED_PACK_ID).size
        if (animatedCount in 3..30) packs += Pack(ANIMATED_PACK_ID, ANIMATED_PACK_NAME, true)
        return packs
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?
    ): Cursor? = when (MATCHER.match(uri)) {
        METADATA_CODE -> metadataCursor(uri, availablePacks())
        SINGLE_METADATA_CODE -> {
            val id = uri.lastPathSegment.orEmpty()
            metadataCursor(uri, availablePacks().filter { it.id == id })
        }
        STICKERS_CODE -> stickersCursor(uri, uri.lastPathSegment.orEmpty())
        else -> throw IllegalArgumentException("Unknown URI: $uri")
    }

    override fun openAssetFile(uri: Uri, mode: String): AssetFileDescriptor? {
        val segments = uri.pathSegments
        if (MATCHER.match(uri) != STICKER_ASSET_CODE || segments.size != 3) return null
        val packId = segments[1]
        val fileName = segments[2]
        if (fileName == TRAY_FILE && (packId == PACK_ID || packId == ANIMATED_PACK_ID)) {
            return try {
                requireNotNull(context).assets.openFd(TRAY_ASSET)
            } catch (e: Exception) {
                Log.e("WA_STICKER", "Cannot open tray icon", e)
                null
            }
        }
        if (packId == PACK_ID && fileName in bundledStaticFiles()) {
            return try {
                requireNotNull(context).assets.openFd("$ASSET_DIR/$fileName")
            } catch (e: Exception) {
                Log.e("WA_STICKER", "Cannot open bundled sticker $fileName", e)
                null
            }
        }
        val file = dynamicFiles(packId).firstOrNull { it.name == fileName } ?: return null
        return try {
            val pfd = ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
            AssetFileDescriptor(pfd, 0, file.length())
        } catch (e: Exception) {
            Log.e("WA_STICKER", "Cannot open sticker asset $file", e)
            null
        }
    }

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor? {
        val segments = uri.pathSegments
        if (MATCHER.match(uri) != STICKER_ASSET_CODE || segments.size != 3) return null
        val packId = segments[1]
        val fileName = segments[2]
        if (packId == PACK_ID && fileName in bundledStaticFiles()) {
            // openFile is retained for callers that use it instead of openAssetFile.
            return try {
                val temp = File(requireNotNull(context).cacheDir, "wa_asset_$fileName")
                requireNotNull(context).assets.open("$ASSET_DIR/$fileName").use { input ->
                    temp.outputStream().use { output -> input.copyTo(output) }
                }
                ParcelFileDescriptor.open(temp, ParcelFileDescriptor.MODE_READ_ONLY)
            } catch (e: Exception) {
                Log.e("WA_STICKER", "Cannot materialize bundled sticker $fileName", e)
                null
            }
        }
        val file = dynamicFiles(packId).firstOrNull { it.name == fileName } ?: return null
        return try {
            ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
        } catch (e: Exception) {
            Log.e("WA_STICKER", "Cannot open sticker file $file", e)
            null
        }
    }

    override fun getType(uri: Uri): String = when (MATCHER.match(uri)) {
        METADATA_CODE -> "vnd.android.cursor.dir/vnd.$AUTHORITY.$METADATA"
        SINGLE_METADATA_CODE -> "vnd.android.cursor.item/vnd.$AUTHORITY.$METADATA"
        STICKERS_CODE -> "vnd.android.cursor.dir/vnd.$AUTHORITY.$STICKERS"
        STICKER_ASSET_CODE -> {
            val name = uri.lastPathSegment.orEmpty()
            if (name == TRAY_FILE) "image/png" else "image/webp"
        }
        else -> throw IllegalArgumentException("Unknown URI: $uri")
    }

    private fun metadataCursor(uri: Uri, packs: List<Pack>): Cursor {
        val cursor = MatrixCursor(arrayOf(
            "sticker_pack_identifier", "sticker_pack_name", "sticker_pack_publisher",
            "sticker_pack_icon", "android_play_store_link", "ios_app_download_link",
            "sticker_pack_publisher_email", "sticker_pack_publisher_website",
            "sticker_pack_privacy_policy_website", "sticker_pack_license_agreement_website",
            "image_data_version", "whatsapp_will_not_cache_stickers", "animated_sticker_pack"
        ))
        val prefs = requireNotNull(context).getSharedPreferences("sticker_pack_versions", android.content.Context.MODE_PRIVATE)
        packs.forEach { pack ->
            cursor.addRow(arrayOf(
                pack.id, pack.name, PACK_PUBLISHER, TRAY_FILE, "", "", "",
                "https://stickerly.app", "https://stickerly.app", "https://stickerly.app",
                prefs.getInt(pack.id, 1).toString(), 0, if (pack.animated) 1 else 0
            ))
        }
        cursor.setNotificationUri(requireNotNull(context).contentResolver, uri)
        return cursor
    }

    private fun stickersCursor(uri: Uri, packId: String): Cursor {
        val cursor = MatrixCursor(arrayOf(
            "sticker_file_name", "sticker_emoji", "sticker_accessibility_text"
        ))
        if (availablePacks().any { it.id == packId }) {
            stickerNames(packId).forEach { name ->
                cursor.addRow(arrayOf<Any>(name, "✨", "Sticker"))
            }
        }
        cursor.setNotificationUri(requireNotNull(context).contentResolver, uri)
        return cursor
    }

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int =
        throw UnsupportedOperationException("Not supported")
    override fun insert(uri: Uri, values: ContentValues?): Uri? =
        throw UnsupportedOperationException("Not supported")
    override fun update(uri: Uri, values: ContentValues?, selection: String?, selectionArgs: Array<out String>?): Int =
        throw UnsupportedOperationException("Not supported")
}
