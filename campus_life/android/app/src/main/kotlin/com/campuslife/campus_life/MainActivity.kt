package com.campuslife.campus_life

import android.app.Activity
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/// Backup files (Data management screen): the system "save as" and "open"
/// dialogs of the Storage Access Framework, so the user can pick Downloads,
/// Drive, etc. and the app needs no storage permission. "pickImage" uses the
/// same picker for event posters and the profile photo, returning a
/// scaled-down JPEG.
class MainActivity : FlutterFragmentActivity() {
    private var pending: MethodChannel.Result? = null
    private var pendingContent: String? = null
    private var pendingMaxSide = DEFAULT_MAX_SIDE

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (pending != null) {
                    result.error("busy", "Another file dialog is open", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "save" -> {
                        pending = result
                        pendingContent = call.argument<String>("content")
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "application/json"
                            putExtra(Intent.EXTRA_TITLE, call.argument<String>("fileName"))
                        }
                        startActivityForResult(intent, REQUEST_SAVE)
                    }
                    "open" -> {
                        pending = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            // Files from messengers often arrive as
                            // octet-stream or text, so don't filter strictly.
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("application/json", "text/*", "application/octet-stream"),
                            )
                        }
                        startActivityForResult(intent, REQUEST_OPEN)
                    }
                    "pickImage" -> {
                        pending = result
                        pendingMaxSide =
                            call.argument<Int>("maxSide") ?: DEFAULT_MAX_SIDE
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                        }
                        startActivityForResult(intent, REQUEST_IMAGE)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Needed for FlutterActivity's activity-result handling")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != REQUEST_SAVE &&
            requestCode != REQUEST_OPEN &&
            requestCode != REQUEST_IMAGE
        ) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        val content = pendingContent
        pending = null
        pendingContent = null
        val uri: Uri? = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            result.success(if (requestCode == REQUEST_SAVE) false else null)
            return
        }
        // File I/O off the UI thread; reply on it.
        Thread {
            try {
                if (requestCode == REQUEST_SAVE) {
                    contentResolver.openOutputStream(uri, "wt")!!.use {
                        it.write((content ?: "").toByteArray(Charsets.UTF_8))
                    }
                    runOnUiThread { result.success(true) }
                } else if (requestCode == REQUEST_IMAGE) {
                    val jpeg = scaledJpeg(uri, pendingMaxSide)
                    runOnUiThread {
                        if (jpeg == null) {
                            result.error("decode", "Not an image", null)
                        } else {
                            result.success(jpeg)
                        }
                    }
                } else {
                    val text = contentResolver.openInputStream(uri)!!.use {
                        it.readBytes().toString(Charsets.UTF_8)
                    }
                    runOnUiThread { result.success(text) }
                }
            } catch (e: Exception) {
                runOnUiThread { result.error("io", e.message, null) }
            }
        }.start()
    }

    /// Decodes the picked image at most [maxSide] px on its longer side and
    /// re-encodes it as JPEG, so a 12 MP photo becomes a few hundred KB.
    private fun scaledJpeg(uri: Uri, maxSide: Int): ByteArray? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        contentResolver.openInputStream(uri)!!.use {
            BitmapFactory.decodeStream(it, null, bounds)
        }
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / (sample * 2) >= maxSide) {
            sample *= 2
        }
        val decoded = contentResolver.openInputStream(uri)!!.use {
            BitmapFactory.decodeStream(it, null, BitmapFactory.Options().apply {
                inSampleSize = sample
            })
        } ?: return null
        val scale = maxSide.toFloat() / maxOf(decoded.width, decoded.height)
        val bitmap = if (scale < 1f) {
            Bitmap.createScaledBitmap(
                decoded,
                (decoded.width * scale).toInt(),
                (decoded.height * scale).toInt(),
                true,
            )
        } else {
            decoded
        }
        val out = java.io.ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, 85, out)
        return out.toByteArray()
    }

    companion object {
        private const val DEFAULT_MAX_SIDE = 1600
        private const val CHANNEL = "campuslife/backup_files"
        private const val REQUEST_SAVE = 4101
        private const val REQUEST_OPEN = 4102
        private const val REQUEST_IMAGE = 4103
    }
}
