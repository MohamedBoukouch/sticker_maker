package com.example.sticker_maker

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.util.Log
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.UUID

class MainActivity : FlutterActivity() {
    private val channelName = "stickerly/native_actions"
    private val addPackRequestCode = 200
    private var pendingResult: MethodChannel.Result? = null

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
                    "openStickerlyPack" -> {
                        launchPackOnly()
                        result.success(true)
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
    private fun prepareAnimatedBytesAndLaunch(bytes: ByteArray, label: String) {
        Thread {
            val prepared = try {
                val dir = File(filesDir, StickerContentProvider.ANIMATED_PACK_DIR)
                if (!dir.exists()) dir.mkdirs()
                val target = File(dir, UUID.randomUUID().toString() + ".webp")
                FileOutputStream(target).use { out -> out.write(bytes) }
                // WhatsApp animated stickers must stay under 500 KB.
                if (target.length() > 500 * 1024) {
                    Log.w(channelName, "animated sticker exceeds 500KB: ${target.length()}")
                }
                true
            } catch (e: Exception) {
                Log.e(channelName, "prepare animated bytes failed", e)
                false
            }
            runOnUiThread {
                if (prepared) {
                    startAddPackIntent(
                        StickerContentProvider.ANIMATED_PACK_ID,
                        StickerContentProvider.ANIMATED_PACK_NAME
                    )
                } else {
                    failPending("error:bytes")
                }
            }
        }.start()
    }

    /** Downloads the sticker, converts it to WebP in the Stickerly pack, then opens WhatsApp. */
    private fun prepareStickerAndLaunch(url: String, label: String) {
        Thread {
            val prepared = try {
                val bytes = download(url)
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
            } catch (e: Exception) {
                Log.e(channelName, "prepare sticker failed", e)
                false
            }

            runOnUiThread {
                if (prepared) {
                    startAddPackIntent(
                        StickerContentProvider.PACK_ID,
                        StickerContentProvider.PACK_NAME
                    )
                } else {
                    pendingResult?.success("error:download")
                    pendingResult = null
                }
            }
        }.start()
    }

    private fun download(urlStr: String): ByteArray {
        val url = URL(urlStr)
        val conn = url.openConnection() as HttpURLConnection
        conn.connectTimeout = 15000
        conn.readTimeout = 20000
        conn.setRequestProperty("User-Agent", "StickerMaker/1.0")
        return conn.inputStream.use { it.readBytes() }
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
            else -> "ok"
        }
        result.success(status)
    }
}