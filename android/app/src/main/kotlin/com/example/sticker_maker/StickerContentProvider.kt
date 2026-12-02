package com.example.sticker_maker

import android.content.ContentProvider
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
 * WhatsApp Sticker API ContentProvider for two dynamic packs:
 *  - "Stickerly"          (static WebP stickers)
 *  - "Stickerly Animated" (animated WebP stickers, e.g. video/GIF based)
 *
 * Stickers the user adds are written as WebP files into
 * filesDir/stickerly_pack or filesDir/stickerly_animated_pack by MainActivity,
 * and served here. The pack sets avoid_cache so WhatsApp re-fetches the
 * (growing) sticker list each time it is opened.
 */
class StickerContentProvider : ContentProvider() {

    companion object {
        const val AUTHORITY = "com.example.sticker_maker.stickercontentprovider"

        // Static pack
        const val PACK_ID = "stickerly"
        const val PACK_NAME = "Stickerly"
        const val PACK_DIR = "stickerly_pack"

        // Animated pack (video / GIF based animated WebP)
        const val ANIMATED_PACK_ID = "stickerly_animated"
        const val ANIMATED_PACK_NAME = "Stickerly Animated"
        const val ANIMATED_PACK_DIR = "stickerly_animated_pack"

        private const val PACK_PUBLISHER = "Stickerly"
        private const val TRAY_FILE = "tray_Cuppy.png"
        private const val TRAY_ASSET = "1/tray_Cuppy.png"

        private const val METADATA = "metadata"
        private const val STICKERS = "stickers"
        private const val STICKERS_ASSET = "stickers_asset"

        private const val METADATA_CODE = 1
        private const val METADATA_CODE_FOR_SINGLE_PACK = 2
        private const val STICKERS_CODE = 3
        private const val STICKERS_ASSET_CODE = 4
        private const val STICKER_PACK_TRAY_ICON_CODE = 5

        val AUTHORITY_URI: Uri = Uri.Builder()
            .scheme(ContentResolver.SCHEME_CONTENT)
            .authority(AUTHORITY)
            .appendPath(METADATA)
            .build()

        private val MATCHER = UriMatcher(UriMatcher.NO_MATCH)

        /** Resolve a pack id to its directory + whether it is animated. */
        fun dirForPack(packId: String?): String = when (packId) {
            ANIMATED_PACK_ID -> ANIMATED_PACK_DIR
            else -> PACK_DIR
        }

        fun isAnimatedPack(packId: String?): Boolean = packId == ANIMATED_PACK_ID
    }

    private fun packDir(packId: String?): File = File(context!!.filesDir, dirForPack(packId))

    override fun onCreate(): Boolean {
        MATCHER.addURI(AUTHORITY, METADATA, METADATA_CODE)
        MATCHER.addURI(AUTHORITY, "$METADATA/*", METADATA_CODE_FOR_SINGLE_PACK)
        MATCHER.addURI(AUTHORITY, "$STICKERS/*", STICKERS_CODE)
        // Exact tray asset first, then any dynamic sticker file.
        MATCHER.addURI(AUTHORITY, "$STICKERS_ASSET/$PACK_ID/$TRAY_FILE", STICKER_PACK_TRAY_ICON_CODE)
        MATCHER.addURI(AUTHORITY, "$STICKERS_ASSET/$ANIMATED_PACK_ID/$TRAY_FILE", STICKER_PACK_TRAY_ICON_CODE)
        MATCHER.addURI(AUTHORITY, "$STICKERS_ASSET/*/*", STICKERS_ASSET_CODE)
        return true
    }

    override fun query(
        uri: Uri,
        projection: Array<out String>?,
        selection: String?,
        selectionArgs: Array<out String>?,
        sortOrder: String?
    ): Cursor? = when (MATCHER.match(uri)) {
        METADATA_CODE -> getPackInfo(uri, PACK_ID, true)
        METADATA_CODE_FOR_SINGLE_PACK -> {
            val packId = uri.lastPathSegment ?: PACK_ID
            if (packId == PACK_ID || packId == ANIMATED_PACK_ID) getPackInfo(uri, packId, true)
            else getPackInfo(uri, packId, false)
        }
        STICKERS_CODE -> getStickers(uri, uri.lastPathSegment)
        else -> throw IllegalArgumentException("Unknown URI: $uri")
    }

    override fun openAssetFile(uri: Uri, mode: String): AssetFileDescriptor? {
        return when (MATCHER.match(uri)) {
            STICKER_PACK_TRAY_ICON_CODE -> try {
                context!!.assets.openFd(TRAY_ASSET)
            } catch (_: Exception) {
                null
            }
            // Wrap the dynamic file descriptor so WhatsApp can read it.
            STICKERS_ASSET_CODE -> {
                val pfd = openFile(uri, mode) ?: return null
                AssetFileDescriptor(pfd, 0, AssetFileDescriptor.UNKNOWN_LENGTH)
            }
            else -> null
        }
    }

    override fun openFile(uri: Uri, mode: String): ParcelFileDescriptor? {
        if (MATCHER.match(uri) != STICKERS_ASSET_CODE) return null
        val segments = uri.pathSegments
        if (segments.size < 3) return null
        val packId = segments[1]
        val fileName = segments[2] ?: return null
        val file = File(packDir(packId), fileName)
        if (!file.exists()) return null
        return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
    }

    override fun getType(uri: Uri): String = when (MATCHER.match(uri)) {
        METADATA_CODE -> "vnd.android.cursor.dir/vnd.$AUTHORITY.$METADATA"
        METADATA_CODE_FOR_SINGLE_PACK -> "vnd.android.cursor.item/vnd.$AUTHORITY.$METADATA"
        STICKERS_CODE -> "vnd.android.cursor.dir/vnd.$AUTHORITY.$STICKERS"
        STICKERS_ASSET_CODE -> "image/webp"
        STICKER_PACK_TRAY_ICON_CODE -> "image/png"
        else -> throw IllegalArgumentException("Unknown URI: $uri")
    }

    private fun getPackInfo(uri: Uri, packId: String, include: Boolean): Cursor {
        val animated = isAnimatedPack(packId)
        val name = if (animated) ANIMATED_PACK_NAME else PACK_NAME
        val cursor = MatrixCursor(
            arrayOf(
                "sticker_pack_identifier",
                "sticker_pack_name",
                "sticker_pack_publisher",
                "sticker_pack_icon",
                "android_play_store_link",
                "ios_app_download_link",
                "sticker_pack_publisher_email",
                "sticker_pack_publisher_website",
                "sticker_pack_privacy_policy_website",
                "sticker_pack_license_agreement_website",
                "image_data_version",
                "whatsapp_will_not_cache_stickers",
                "animated_sticker_pack"
            )
        )
        if (include) {
            cursor.newRow().apply {
                add(packId)
                add(name)
                add(PACK_PUBLISHER)
                add(TRAY_FILE)
                add("")
                add("")
                add("")
                add("https://stickerly.app")
                add("https://stickerly.app")
                add("https://stickerly.app")
                add("1")
                add(1) // avoid cache -> WhatsApp reloads the growing pack
                // 1 => every sticker in this pack is animated WebP.
                add(if (animated) 1 else 0)
            }
        }
        cursor.setNotificationUri(context!!.contentResolver, uri)
        return cursor
    }

    private fun getStickers(uri: Uri, packId: String?): Cursor {
        val cursor = MatrixCursor(
            arrayOf("sticker_file_name", "sticker_emoji", "sticker_accessibility_text")
        )
        if (packId == PACK_ID || packId == ANIMATED_PACK_ID) {
            val dir = packDir(packId)
            dir.listFiles { f -> f.isFile && f.name.endsWith(".webp") }
                ?.sortedBy { it.name }
                ?.forEach { cursor.addRow(arrayOf<Any?>(it.name, "✨", "Stickerly sticker")) }
        }
        cursor.setNotificationUri(context!!.contentResolver, uri)
        return cursor
    }

    override fun delete(uri: Uri, selection: String?, selectionArgs: Array<out String>?): Int =
        throw UnsupportedOperationException("Not supported")

    override fun insert(uri: Uri, values: ContentValues?): Uri? =
        throw UnsupportedOperationException("Not supported")

    override fun update(
        uri: Uri,
        values: ContentValues?,
        selection: String?,
        selectionArgs: Array<out String>?
    ): Int = throw UnsupportedOperationException("Not supported")
}