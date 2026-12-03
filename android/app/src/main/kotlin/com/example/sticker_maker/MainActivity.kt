package com.example.sticker_maker

import android.app.Activity
import android.Manifest
import android.content.pm.PackageManager
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.media.MediaScannerConnection
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private val channelName = "stickerly/native_actions"
    private val addPackRequestCode = 200
    private var pendingResult: MethodChannel.Result? = null
    private val galleryPermissionRequestCode = 302
    private var pendingGalleryResult: MethodChannel.Result? = null
    private var pendingGallerySource: File? = null
    private var pendingGalleryName: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "addStickerToWhatsApp" -> {
                        if (pendingResult != null) {
                            result.success("busy")
                            return@setMethodCallHandler
                        }
                        val url = call.argument<String>("url") ?: ""
                        val label = call.argument<String>("label") ?: "Sticker"
                        pendingResult = result
                        prepareStickerAndLaunch(url, label)
                    }
                    "downloadSticker" -> {
                        val url = call.argument<String>("url") ?: ""
                        val label = call.argument<String>("label") ?: "Sticker"
                        Thread {
                            val ok = try {
                                val bytes = download(url)
                                saveToDownloads(bytes, label, url)
                            } catch (e: Exception) {
                                Log.e(channelName, "download failed", e)
                                false
                            }
                            runOnUiThread { result.success(ok) }
                        }.start()
                    }
                    "addStickerBytesToWhatsApp" -> {
                        if (pendingResult != null) {
                            result.success("busy")
                            return@setMethodCallHandler
                        }
                        val bytes = call.argument<ByteArray>("bytes")
                        val label = call.argument<String>("label") ?: "Sticker"
                        if (bytes == null || bytes.isEmpty()) {
                            result.success("error:bytes")
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        prepareBytesAndLaunch(bytes, label)
                    }
                    "addAnimatedStickerBytesToWhatsApp" -> {
                        if (pendingResult != null) {
                            result.success("busy")
                            return@setMethodCallHandler
                        }
                        val bytes = call.argument<ByteArray>("bytes")
                        val label = call.argument<String>("label") ?: "Sticker"
                        if (bytes == null || bytes.isEmpty()) {
                            result.success("error:bytes")
                            return@setMethodCallHandler
                        }
                        pendingResult = result
                        prepareAnimatedBytesAndLaunch(bytes, label)
                    }
                    "saveVideoToGallery" -> {
                        val path = call.argument<String>("path")
                        val displayName = call.argument<String>("displayName") ?: "TASticker_sound_${System.currentTimeMillis()}.mp4"
                        if (path.isNullOrBlank()) {
                            result.success(mapOf("saved" to false, "error" to "missing_path"))
                        } else {
                            val source = File(path)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M &&
                                Build.VERSION.SDK_INT < Build.VERSION_CODES.Q &&
                                checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED
                            ) {
                                if (pendingGalleryResult != null) {
                                    result.success(mapOf("saved" to false, "error" to "busy"))
                                } else {
                                    pendingGalleryResult = result
                                    pendingGallerySource = source
                                    pendingGalleryName = displayName
                                    requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), galleryPermissionRequestCode)
                                }
                            } else {
                                saveVideoToGalleryAsync(source, displayName, result)
                            }
                        }
                    }
                    "openWhatsApp" -> {
                        result.success(openWhatsAppApp())
                    }
                    "openStickerlyPack" -> {
                        launchPackOnly()
                        result.success(true)
                    }
                    "getAnimatedStickerCollectionCount" -> {
                        result.success(animatedCollectionCount())
                    }
                    "saveAnimatedStickerToCollection" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(mapOf("saved" to false, "count" to animatedCollectionCount(), "error" to "empty"))
                        } else {
                            Thread {
                                val response = try {
                                    val validation = validateAnimatedWebp(bytes)
                                    if (!validation.valid) {
                                        mapOf("saved" to false, "count" to animatedCollectionCount(), "error" to validation.reason)
                                    } else {
                                        storeAnimatedStickerInCollection(bytes)
                                        mapOf("saved" to true, "count" to animatedCollectionCount(), "error" to "")
                                    }
                                } catch (e: Exception) {
                                    Log.e(channelName, "saveAnimatedStickerToCollection failed", e)
                                    mapOf("saved" to false, "count" to animatedCollectionCount(), "error" to (e.message ?: "storage"))
                                }
                                runOnUiThread { result.success(response) }
                            }.start()
                        }
                    }
                    "saveAnimatedSticker" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val label = call.argument<String>("label") ?: "Sticker"
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                        } else {
                            Thread {
                                val ok = try {
                                    saveWebpToDownloads(bytes, label)
                                } catch (e: Exception) {
                                    Log.e(channelName, "saveAnimatedSticker failed", e)
                                    false
                                }
                                runOnUiThread { result.success(ok) }
                            }.start()
                        }
                    }
                    "saveSticker" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val label = call.argument<String>("label") ?: "Sticker"
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                        } else {
                            Thread {
                                val ok = try {
                                    savePngToDownloads(bytes, label)
                                } catch (e: Exception) {
                                    Log.e(channelName, "saveSticker failed", e)
                                    false
                                }
                                runOnUiThread { result.success(ok) }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * STATIC-ONLY export path: Flutter sends a captured PNG canvas, and this
     * method writes a single-frame WebP. It must not be used for video/GIF.
     * Animated WebP encoding/import is not implemented in this native channel.
     */
    private fun prepareBytesAndLaunch(bytes: ByteArray, label: String) {
        Thread {
            val prepared = try {
                val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                if (bitmap == null) throw IllegalStateException("decode failed")

                val side = minOf(bitmap.width, bitmap.height)
                val cropped = Bitmap.createBitmap(
                    bitmap,
                    (bitmap.width - side) / 2,
                    (bitmap.height - side) / 2,
                    side,
                    side
                )
                val scaled = Bitmap.createScaledBitmap(cropped, 512, 512, true)

                val dir = File(filesDir, StickerContentProvider.PACK_DIR)
                if (!dir.exists()) dir.mkdirs()
                val target = File(dir, UUID.randomUUID().toString() + ".webp")
                FileOutputStream(target).use { out ->
                    scaled.compress(Bitmap.CompressFormat.WEBP, 80, out)
                }
                if (target.length() > 100 * 1024) {
                    FileOutputStream(target).use { out ->
                        scaled.compress(Bitmap.CompressFormat.WEBP, 45, out)
                    }
                }
                true
            } catch (e: Exception) {
                Log.e(channelName, "prepare bytes failed", e)
                false
            }
            runOnUiThread {
                if (prepared) startAddPackIntent(
                    StickerContentProvider.PACK_ID,
                    StickerContentProvider.PACK_NAME
                ) else failPending("error:bytes")
            }
        }.start()
    }

    /**
     * ANIMATED export path: Flutter sends an already-encoded animated WebP
     * (512x512, <=10s, <500KB). It is written into the animated pack and
     * WhatsApp is opened on that pack so the sticker plays as a video.
     */
    private fun animatedCollectionDir(): File = File(filesDir, "animated_sticker_collection")

    private fun animatedCollectionCount(): Int = animatedCollectionDir()
        .listFiles { f -> f.isFile && f.extension.equals("webp", true) }
        ?.count { file -> try { validateAnimatedWebp(file.readBytes()).valid } catch (_: Exception) { false } } ?: 0

    /** Persistent personal collection: independent from WhatsApp's 3–30 pack limit. */
    private fun storeAnimatedStickerInCollection(bytes: ByteArray): File {
        val validation = validateAnimatedWebp(bytes)
        if (!validation.valid) throw IllegalArgumentException(validation.reason)
        val dir = animatedCollectionDir()
        if (!dir.exists() && !dir.mkdirs()) throw IllegalStateException("Could not create animated sticker collection")
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
        val target = File(dir, "$digest.webp")
        if (target.exists() && target.length() == bytes.size.toLong()) return target
        val temporary = File(dir, ".$digest.tmp")
        try {
            FileOutputStream(temporary).use { it.write(bytes) }
            if (temporary.length() != bytes.size.toLong() || !validateAnimatedWebp(temporary.readBytes()).valid) {
                throw IllegalStateException("Stored animation failed verification")
            }
            if (!temporary.renameTo(target)) throw IllegalStateException("Could not commit animated sticker file")
        } finally { if (temporary.exists()) temporary.delete() }
        return target
    }

    private fun syncAnimatedCollectionToPack() {
        val packDir = File(filesDir, StickerContentProvider.ANIMATED_PACK_DIR)
        if (!packDir.exists() && !packDir.mkdirs()) throw IllegalStateException("Could not prepare WhatsApp pack")
        packDir.listFiles { f -> f.isFile && f.extension.equals("webp", true) }?.forEach { it.delete() }
        val files = animatedCollectionDir().listFiles { f -> f.isFile && f.extension.equals("webp", true) }
            ?.filter { file -> try { validateAnimatedWebp(file.readBytes()).valid } catch (_: Exception) { false } }
            ?.sortedBy { it.name }.orEmpty().take(30)
        files.forEach { file -> storeAnimatedSticker(file.readBytes()) }
        contentResolver.notifyChange(StickerContentProvider.AUTHORITY_URI, null)
    }

    private fun animatedStickerCount(): Int {
        val dir = File(filesDir, StickerContentProvider.ANIMATED_PACK_DIR)
        return dir.listFiles { f -> f.isFile && f.extension.equals("webp", true) }
            ?.count { file ->
                try { validateAnimatedWebp(file.readBytes()).valid } catch (_: Exception) { false }
            } ?: 0
    }

    /** Stores one validated animation once; identical bytes never create duplicates. */
    private fun storeAnimatedSticker(bytes: ByteArray): File {
        val validation = validateAnimatedWebp(bytes)
        if (!validation.valid) throw IllegalArgumentException(validation.reason)
        val dir = File(filesDir, StickerContentProvider.ANIMATED_PACK_DIR)
        if (!dir.exists() && !dir.mkdirs()) throw IllegalStateException("Could not create animated sticker collection")
        val digest = MessageDigest.getInstance("SHA-256").digest(bytes)
            .joinToString("") { "%02x".format(it) }
        val target = File(dir, "$digest.webp")
        if (target.exists() && target.length() == bytes.size.toLong()) return target
        // Also recognize files created by older builds, which used random names.
        val previousCopy = dir.listFiles { f -> f.isFile && f.extension.equals("webp", true) }
            ?.firstOrNull { file ->
                try {
                    MessageDigest.getInstance("SHA-256").digest(file.readBytes())
                        .joinToString("") { "%02x".format(it) } == digest
                } catch (_: Exception) { false }
            }
        if (previousCopy != null) return previousCopy
        if (animatedStickerCount() >= 30) throw IllegalStateException("WhatsApp packs support at most 30 animated stickers")
        val temporary = File(dir, ".$digest.tmp")
        try {
            FileOutputStream(temporary).use { it.write(bytes) }
            if (temporary.length() != bytes.size.toLong() || !validateAnimatedWebp(temporary.readBytes()).valid) {
                throw IllegalStateException("Stored animation failed verification")
            }
            if (!temporary.renameTo(target)) throw IllegalStateException("Could not commit animated sticker file")
        } finally {
            if (temporary.exists()) temporary.delete()
        }
        val prefs = getSharedPreferences("sticker_pack_versions", MODE_PRIVATE)
        prefs.edit().putInt(
            StickerContentProvider.ANIMATED_PACK_ID,
            prefs.getInt(StickerContentProvider.ANIMATED_PACK_ID, 1) + 1
        ).apply()
        contentResolver.notifyChange(StickerContentProvider.AUTHORITY_URI, null)
        return target
    }

    private fun prepareAnimatedBytesAndLaunch(bytes: ByteArray, label: String) {
        Thread {
            val status = try {
                storeAnimatedStickerInCollection(bytes)
                syncAnimatedCollectionToPack()
                val count = animatedStickerCount()
                if (count < 3) "need_more_stickers:$count" else "ready"
            } catch (e: Exception) {
                Log.e(channelName, "prepare animated bytes failed", e)
                "error:bytes"
            }
            runOnUiThread {
                when {
                    status.startsWith("need_more_stickers:") -> failPending(status)
                    status == "ready" -> startAddPackIntent(
                        StickerContentProvider.ANIMATED_PACK_ID,
                        StickerContentProvider.ANIMATED_PACK_NAME
                    )
                    else -> failPending(status)
                }
            }
        }.start()
    }

    private fun prepareStickerAndLaunch(url: String, label: String) {
        Thread {
            var wroteAnimated = false
            val prepared = try {
                val bytes = download(url)

                // If the source is already a genuine animated WebP, keep it
                // animated and add it to the animated pack instead of
                // flattening it to a single static frame.
                val animated = validateAnimatedWebp(bytes)
                if (animated.valid) {
                    val dir = File(filesDir, StickerContentProvider.ANIMATED_PACK_DIR)
                    if (!dir.exists()) dir.mkdirs()
                    val target = File(dir, UUID.randomUUID().toString() + ".webp")
                    FileOutputStream(target).use { out -> out.write(bytes) }
                    wroteAnimated = true
                    true
                } else {
                    val bitmap = BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
                    if (bitmap == null) throw IllegalStateException("decode failed")

                    // WhatsApp requires square 512x512 WebP stickers.
                    val side = minOf(bitmap.width, bitmap.height)
                    val cropped = Bitmap.createBitmap(
                        bitmap,
                        (bitmap.width - side) / 2,
                        (bitmap.height - side) / 2,
                        side,
                        side
                    )
                    val scaled = Bitmap.createScaledBitmap(cropped, 512, 512, true)

                    val dir = File(filesDir, StickerContentProvider.PACK_DIR)
                    if (!dir.exists()) dir.mkdirs()
                    val target = File(dir, UUID.randomUUID().toString() + ".webp")
                    FileOutputStream(target).use { out ->
                        scaled.compress(Bitmap.CompressFormat.WEBP, 80, out)
                    }
                    // Keep static stickers under WhatsApp's 100 KB limit.
                    if (target.length() > 100 * 1024) {
                        FileOutputStream(target).use { out ->
                            scaled.compress(Bitmap.CompressFormat.WEBP, 45, out)
                        }
                    }
                    true
                }
            } catch (e: Exception) {
                Log.e(channelName, "prepare sticker failed", e)
                false
            }

            runOnUiThread {
                if (prepared) {
                    if (wroteAnimated) {
                        startAddPackIntent(
                            StickerContentProvider.ANIMATED_PACK_ID,
                            StickerContentProvider.ANIMATED_PACK_NAME
                        )
                    } else {
                        startAddPackIntent(
                            StickerContentProvider.PACK_ID,
                            StickerContentProvider.PACK_NAME
                        )
                    }
                } else {
                    pendingResult?.success("error:download")
                    pendingResult = null
                }
            }
        }.start()
    }

    private data class AnimatedWebpValidation(
        val valid: Boolean,
        val reason: String,
        val frameCount: Int = 0,
        val durationMs: Long = 0L
    )

    /** Parses the RIFF/WebP container; extension alone is never trusted. */
    private fun validateAnimatedWebp(bytes: ByteArray): AnimatedWebpValidation {
        fun u24(offset: Int): Long =
            (bytes[offset].toLong() and 0xff) or
                ((bytes[offset + 1].toLong() and 0xff) shl 8) or
                ((bytes[offset + 2].toLong() and 0xff) shl 16)
        fun u32(offset: Int): Long =
            (bytes[offset].toLong() and 0xff) or
                ((bytes[offset + 1].toLong() and 0xff) shl 8) or
                ((bytes[offset + 2].toLong() and 0xff) shl 16) or
                ((bytes[offset + 3].toLong() and 0xff) shl 24)

        if (bytes.size < 30 || bytes.size > 500 * 1024) {
            return AnimatedWebpValidation(false, "Animated WebP must be non-empty and no larger than 500 KiB")
        }
        if (String(bytes, 0, 4, Charsets.US_ASCII) != "RIFF" ||
            String(bytes, 8, 4, Charsets.US_ASCII) != "WEBP") {
            return AnimatedWebpValidation(false, "File is not a RIFF/WebP container")
        }

        var offset = 12
        if (u32(4).toInt() != bytes.size - 8) {
            return AnimatedWebpValidation(false, "Invalid RIFF length")
        }
        var hasVp8x = false
        var hasAnim = false
        var animationFlag = false
        var minFrameDuration = Long.MAX_VALUE
        var width = 0L
        var height = 0L
        var frameCount = 0
        var duration = 0L
        while (offset + 8 <= bytes.size) {
            val chunk = String(bytes, offset, 4, Charsets.US_ASCII)
            val size = u32(offset + 4).toInt()
            val data = offset + 8
            if (size < 0 || data + size > bytes.size) {
                return AnimatedWebpValidation(false, "Malformed WebP chunk")
            }
            when (chunk) {
                "VP8X" -> {
                    if (size < 10) return AnimatedWebpValidation(false, "Malformed VP8X header")
                    hasVp8x = true
                    animationFlag = (bytes[data].toInt() and 0x02) != 0
                    width = u24(data + 4) + 1
                    height = u24(data + 7) + 1
                }
                "ANIM" -> hasAnim = true
                "ANMF" -> {
                    if (size < 16) return AnimatedWebpValidation(false, "Malformed animation frame")
                    frameCount++
                    val frameDuration = u24(data + 12)
                    duration += frameDuration
                    minFrameDuration = minOf(minFrameDuration, frameDuration)
                }
            }
            offset = data + size + (size and 1)
        }

        if (!hasVp8x || !hasAnim || !animationFlag || frameCount < 2 || minFrameDuration < 8L) {
            return AnimatedWebpValidation(false, "WebP does not contain a genuine multi-frame animation", frameCount, duration)
        }
        if (width != 512L || height != 512L) {
            return AnimatedWebpValidation(false, "Sticker dimensions must be 512×512", frameCount, duration)
        }
        if (duration <= 0L || duration > 10_000L) {
            return AnimatedWebpValidation(false, "Animation duration must be greater than 0 and no more than 10 seconds", frameCount, duration)
        }
        return AnimatedWebpValidation(true, "valid", frameCount, duration)
    }

    private fun download(urlStr: String): ByteArray {
        val url = URL(urlStr)
        val conn = url.openConnection() as HttpURLConnection
        conn.connectTimeout = 15000
        conn.readTimeout = 20000
        conn.setRequestProperty("User-Agent", "StickerMaker/1.0")
        return conn.inputStream.use { it.readBytes() }
    }

    private fun saveVideoToGalleryAsync(source: File, displayName: String, result: MethodChannel.Result) {
        Thread {
            val response = try {
                saveVideoToGallery(source, displayName)
            } catch (e: Exception) {
                Log.e(channelName, "saveVideoToGallery failed", e)
                mapOf("saved" to false, "error" to (e.message ?: "storage_error"))
            }
            runOnUiThread { result.success(response) }
        }.start()
    }

    @Deprecated("Deprecated in Java")
    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != galleryPermissionRequestCode) return
        val result = pendingGalleryResult ?: return
        val source = pendingGallerySource
        val displayName = pendingGalleryName
        pendingGalleryResult = null
        pendingGallerySource = null
        pendingGalleryName = null
        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED && source != null && displayName != null) {
            saveVideoToGalleryAsync(source, displayName, result)
        } else {
            result.success(mapOf("saved" to false, "error" to "storage_permission_denied"))
        }
    }

    /**
     * Saves a generated MP4 into the public Movies/TASticker gallery folder.
     * Uses MediaStore on Android 10+ and the public Movies directory on older devices.
     */
    private fun saveVideoToGallery(source: File, requestedName: String): Map<String, Any?> {
        if (!source.exists() || !source.isFile || source.length() <= 0L) {
            return mapOf("saved" to false, "error" to "source_missing_or_empty")
        }
        val safeBase = requestedName.substringBeforeLast('.', requestedName)
            .replace(Regex("[^A-Za-z0-9_-]"), "_")
            .ifBlank { "TASticker_sound_${System.currentTimeMillis()}" }
        val displayName = if (safeBase.endsWith(".mp4", true)) safeBase else "$safeBase.mp4"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Video.Media.DISPLAY_NAME, displayName)
                put(MediaStore.Video.Media.MIME_TYPE, "video/mp4")
                put(MediaStore.Video.Media.RELATIVE_PATH, "Movies/TASticker")
                put(MediaStore.Video.Media.IS_PENDING, 1)
            }
            val uri = contentResolver.insert(MediaStore.Video.Media.EXTERNAL_CONTENT_URI, values)
                ?: return mapOf("saved" to false, "error" to "mediastore_insert_failed")
            try {
                contentResolver.openOutputStream(uri, "w")?.use { output ->
                    source.inputStream().use { input -> input.copyTo(output) }
                } ?: throw IllegalStateException("Could not open gallery output stream")
                val complete = ContentValues().apply { put(MediaStore.Video.Media.IS_PENDING, 0) }
                contentResolver.update(uri, complete, null, null)
                return mapOf("saved" to true, "uri" to uri.toString(), "displayName" to displayName)
            } catch (e: Exception) {
                contentResolver.delete(uri, null, null)
                throw e
            }
        }

        @Suppress("DEPRECATION")
        val directory = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MOVIES), "TASticker")
        if (!directory.exists() && !directory.mkdirs()) {
            return mapOf("saved" to false, "error" to "cannot_create_movies_folder")
        }
        val target = File(directory, displayName)
        source.inputStream().use { input -> target.outputStream().use { output -> input.copyTo(output) } }
        MediaScannerConnection.scanFile(this, arrayOf(target.absolutePath), arrayOf("video/mp4"), null)
        return mapOf("saved" to true, "path" to target.absolutePath, "displayName" to displayName)
    }

    /** Opens the installed consumer WhatsApp app, falling back to WhatsApp Business. */
    private fun openWhatsAppApp(): Boolean {
        val packages = listOf("com.whatsapp", "com.whatsapp.w4b")
        for (packageName in packages) {
            try {
                val launchIntent = packageManager.getLaunchIntentForPackage(packageName) ?: continue
                launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(launchIntent)
                return true
            } catch (e: Exception) {
                Log.w(channelName, "Could not launch $packageName", e)
            }
        }
        return false
    }

    /** Saves raw PNG bytes into Downloads/Stickerly. */
    private fun savePngToDownloads(bytes: ByteArray, label: String): Boolean {
        val safe = label.replace(Regex("[^A-Za-z0-9_-]"), "_").ifBlank { "sticker" }
        val displayName = "${safe}_${UUID.randomUUID().toString().take(8)}.png"
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, displayName)
                put(MediaStore.Downloads.MIME_TYPE, "image/png")
                put(MediaStore.Downloads.RELATIVE_PATH, "Download/Stickerly")
            }
            val resolver = contentResolver
            val item = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: return false
            resolver.openOutputStream(item)?.use { it.write(bytes) } ?: return false
            true
        } else {
            @Suppress("DEPRECATION")
            val dir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                "Stickerly"
            )
            if (!dir.exists()) dir.mkdirs()
            File(dir, displayName).writeBytes(bytes)
            true
        }
    }

    /** Saves raw animated WebP bytes into Downloads/Stickerly. */
    private fun saveWebpToDownloads(bytes: ByteArray, label: String): Boolean {
        val safe = label.replace(Regex("[^A-Za-z0-9_-]"), "_").ifBlank { "sticker" }
        val displayName = "${safe}_${UUID.randomUUID().toString().take(8)}.webp"
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, displayName)
                put(MediaStore.Downloads.MIME_TYPE, "image/webp")
                put(MediaStore.Downloads.RELATIVE_PATH, "Download/Stickerly")
            }
            val resolver = contentResolver
            val item = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: return false
            resolver.openOutputStream(item)?.use { it.write(bytes) } ?: return false
            true
        } else {
            @Suppress("DEPRECATION")
            val dir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                "Stickerly"
            )
            if (!dir.exists()) dir.mkdirs()
            File(dir, displayName).writeBytes(bytes)
            true
        }
    }

    /** Saves the sticker bytes into the device's Downloads/Stickerly folder. */
    private fun saveToDownloads(bytes: ByteArray, label: String, url: String): Boolean {
        val ext = when {
            url.substringBefore('?').endsWith(".gif", true) -> "gif"
            url.substringBefore('?').endsWith(".webp", true) -> "webp"
            else -> "png"
        }
        val mime = when (ext) {
            "gif" -> "image/gif"
            "webp" -> "image/webp"
            else -> "image/png"
        }
        val safe = label.replace(Regex("[^A-Za-z0-9_-]"), "_").ifBlank { "sticker" }
        val displayName = "${safe}_${UUID.randomUUID().toString().take(8)}.$ext"

        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val values = ContentValues().apply {
                put(MediaStore.Downloads.DISPLAY_NAME, displayName)
                put(MediaStore.Downloads.MIME_TYPE, mime)
                put(MediaStore.Downloads.RELATIVE_PATH, "Download/Stickerly")
            }
            val resolver = contentResolver
            val item = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: return false
            resolver.openOutputStream(item)?.use { it.write(bytes) } ?: return false
            true
        } else {
            @Suppress("DEPRECATION")
            val dir = File(
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_DOWNLOADS),
                "Stickerly"
            )
            if (!dir.exists()) dir.mkdirs()
            File(dir, displayName).writeBytes(bytes)
            true
        }
    }

    /** Launches WhatsApp's ENABLE_STICKER_PACK flow for the given pack. */
    private fun startAddPackIntent(packId: String, packName: String) {
        val base = Intent("com.whatsapp.intent.action.ENABLE_STICKER_PACK").apply {
            putExtra("sticker_pack_id", packId)
            putExtra("sticker_pack_authority", StickerContentProvider.AUTHORITY)
            putExtra("sticker_pack_name", packName)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        // Try WhatsApp, then WhatsApp Business, then any handler. Do NOT gate on
        // resolveActivity(): package visibility can report null even when launch works.
        val attempts = listOf(
            Intent(base).setPackage("com.whatsapp"),
            Intent(base).setPackage("com.whatsapp.w4b"),
            base
        )
        for (intent in attempts) {
            try {
                startActivityForResult(intent, addPackRequestCode)
                return
            } catch (_: ActivityNotFoundException) {
                // try next
            } catch (_: Exception) {
                failPending("error")
                return
            }
        }
        failPending("no_whatsapp")
    }

    /** Opens WhatsApp's Stickerly pack screen without preparing a new sticker. */
    private fun launchPackOnly() {
        val base = Intent("com.whatsapp.intent.action.ENABLE_STICKER_PACK").apply {
            putExtra("sticker_pack_id", StickerContentProvider.PACK_ID)
            putExtra("sticker_pack_authority", StickerContentProvider.AUTHORITY)
            putExtra("sticker_pack_name", StickerContentProvider.PACK_NAME)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        val attempts = listOf(
            Intent(base).setPackage("com.whatsapp"),
            Intent(base).setPackage("com.whatsapp.w4b"),
            base
        )
        for (intent in attempts) {
            try {
                startActivityForResult(intent, 201)
                return
            } catch (_: ActivityNotFoundException) {
            } catch (_: Exception) {
            }
        }
    }

    private fun failPending(status: String) {
        pendingResult?.success(status)
        pendingResult = null
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != addPackRequestCode && requestCode != 201) return
        val extras = data?.extras
        val validationError = extras?.getString("validation_error")
        Log.e("WA_STICKER", "req=$requestCode result=$resultCode validationError=$validationError extras=$extras")
        val result = pendingResult ?: return
        pendingResult = null

        val status = when {
            extras == null -> "cancelled"
            extras.getBoolean("add_successful", false) -> "ok"
            extras.getBoolean("already_added", false) -> "ok"
            extras.containsKey("validation_error") -> "error:$validationError"
            extras.getBoolean("USER_CANCELLED", false) -> "cancelled"
            resultCode == Activity.RESULT_CANCELED -> "cancelled"
            else -> "error:unconfirmed"
        }
        result.success(status)
    }
}