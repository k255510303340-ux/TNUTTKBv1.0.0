package com.tnuttkb.app

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "vn.tnut.app/file_downloader"
        ).setMethodCallHandler { call, result ->
            if (call.method == "saveToDownloads") {
                val fileName = call.argument<String>("fileName") ?: "hoa_don_tnut.pdf"
                val bytes = call.argument<ByteArray>("bytes")
                val mimeType = call.argument<String>("mimeType") ?: "application/pdf"
                if (bytes == null) {
                    result.error("INVALID_ARGS", "Thiếu dữ liệu file.", null)
                    return@setMethodCallHandler
                }
                try {
                    val savedLocation = saveBytesToDownloads(fileName, bytes, mimeType)
                    result.success(savedLocation)
                } catch (e: Exception) {
                    result.error(
                        "SAVE_ERROR",
                        e.localizedMessage ?: "Không lưu được file.",
                        null
                    )
                }
            } else {
                result.notImplemented()
            }
        }
    }

    private fun saveBytesToDownloads(
        fileName: String,
        bytes: ByteArray,
        mimeType: String
    ): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            val resolver = applicationContext.contentResolver
            val values = ContentValues().apply {
                put(MediaStore.MediaColumns.DISPLAY_NAME, fileName)
                put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
                put(
                    MediaStore.MediaColumns.RELATIVE_PATH,
                    "${Environment.DIRECTORY_DOWNLOADS}/TNUT"
                )
                put(MediaStore.MediaColumns.IS_PENDING, 1)
            }
            val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
                ?: throw IOException("Không tạo được tệp trong thư mục Tải xuống.")
            try {
                resolver.openOutputStream(uri)?.use { stream ->
                    stream.write(bytes)
                    stream.flush()
                } ?: throw IOException("Không mở được luồng ghi tệp.")

                values.clear()
                values.put(MediaStore.MediaColumns.IS_PENDING, 0)
                resolver.update(uri, values, null, null)
                return "Download/TNUT/$fileName"
            } catch (e: Exception) {
                resolver.delete(uri, null, null)
                throw e
            }
        } else {
            // Android 9 trở xuống: lưu vào thư mục Downloads riêng của app để không cần quyền bộ nhớ
            val baseDir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: filesDir
            if (!baseDir.exists()) baseDir.mkdirs()
            val outFile = File(baseDir, fileName)
            outFile.writeBytes(bytes)
            return outFile.absolutePath
        }
    }
}