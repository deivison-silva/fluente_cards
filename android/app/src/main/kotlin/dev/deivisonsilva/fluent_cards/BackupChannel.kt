package dev.deivisonsilva.fluent_cards

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Backups in a folder the user picks (Storage Access Framework: no storage
 * permission needed, and the files survive uninstalling the app), restoring
 * from a picked file, and sharing a copy (Drive, e-mail…).
 *
 * File work runs off the main thread; results come back on it.
 */
class BackupChannel(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "dev.deivisonsilva.fluent_cards/backup")
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    /** The picker waiting for its answer (only one at a time). */
    private var pending: Pair<Int, MethodChannel.Result>? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickFolder" -> startPicker(
                PICK_FOLDER,
                Intent(Intent.ACTION_OPEN_DOCUMENT_TREE),
                result,
            )
            "pickFile" -> startPicker(
                PICK_FILE,
                Intent(Intent.ACTION_OPEN_DOCUMENT)
                    .addCategory(Intent.CATEGORY_OPENABLE)
                    // JSON often shows up as text or octet-stream.
                    .setType("*/*"),
                result,
            )
            "folderLabel" -> background(result) { folderLabel(call.uri()) }
            "write" -> background(result) {
                write(call.uri(), call.argument<String>("name")!!, call.argument<String>("content")!!)
                null
            }
            "list" -> background(result) { list(call.uri(), call.argument<String>("prefix")!!) }
            "delete" -> background(result) {
                delete(call.uri(), call.argument<String>("name")!!)
                null
            }
            "share" -> background(result) {
                val file = File(activity.cacheDir, "backups").apply { mkdirs() }
                    .resolve(call.argument<String>("name")!!)
                file.writeText(call.argument<String>("content")!!)
                val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.backups", file)
                main.post {
                    val send = Intent(Intent.ACTION_SEND)
                        .setType("application/json")
                        .putExtra(Intent.EXTRA_STREAM, uri)
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                    // As ClipData too, so the chooser itself may read the
                    // file (for its preview), not only the app picked.
                    send.clipData = ClipData.newRawUri(null, uri)
                    activity.startActivity(
                        Intent.createChooser(send, "Enviar backup")
                            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
                    )
                }
                null
            }
            else -> result.notImplemented()
        }
    }

    private fun MethodCall.uri(): Uri = Uri.parse(argument<String>("folder")!!)

    private fun startPicker(code: Int, intent: Intent, result: MethodChannel.Result) {
        pending?.second?.success(null) // a stale picker counts as cancelled
        pending = code to result
        try {
            activity.startActivityForResult(intent, code)
        } catch (e: Exception) {
            pending = null
            result.error("unavailable", e.message, null)
        }
    }

    /** Forwarded from the activity; `true` when it was one of ours. */
    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        val (code, result) = pending ?: return false
        if (code != requestCode) return false
        pending = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return true
        }
        when (code) {
            PICK_FOLDER -> {
                // Keeps access after restarts, so daily backups need no prompt.
                activity.contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION,
                )
                result.success(uri.toString())
            }
            PICK_FILE -> background(result) {
                activity.contentResolver.openInputStream(uri)!!.use {
                    it.readBytes().toString(Charsets.UTF_8)
                }
            }
        }
        return true
    }

    private fun background(result: MethodChannel.Result, work: () -> Any?) {
        io.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Exception) {
                main.post { result.error("io", e.message ?: e.javaClass.simpleName, null) }
            }
        }
    }

    // ── Folder access ──────────────────────────────────────────────────

    private fun folderDocument(tree: Uri): Uri =
        DocumentsContract.buildDocumentUriUsingTree(tree, DocumentsContract.getTreeDocumentId(tree))

    /** The folder's name, or null when access was lost (folder deleted…). */
    private fun folderLabel(tree: Uri): String? {
        val stillGranted = activity.contentResolver.persistedUriPermissions
            .any { it.uri == tree && it.isWritePermission }
        if (!stillGranted) return null
        return activity.contentResolver.query(
            folderDocument(tree),
            arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
            null, null, null,
        )?.use { if (it.moveToFirst()) it.getString(0) else null }
    }

    /** name → document id of the folder's files. */
    private fun children(tree: Uri): Map<String, String> {
        val childrenUri = DocumentsContract.buildChildDocumentsUriUsingTree(
            tree,
            DocumentsContract.getTreeDocumentId(tree),
        )
        val found = mutableMapOf<String, String>()
        activity.contentResolver.query(
            childrenUri,
            arrayOf(
                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
            ),
            null, null, null,
        )?.use {
            while (it.moveToNext()) found[it.getString(1)] = it.getString(0)
        }
        return found
    }

    private fun write(tree: Uri, name: String, content: String) {
        val existing = children(tree)[name]
        val target = if (existing != null) {
            DocumentsContract.buildDocumentUriUsingTree(tree, existing)
        } else {
            DocumentsContract.createDocument(
                activity.contentResolver,
                folderDocument(tree),
                "application/json",
                name,
            ) ?: throw IllegalStateException("Could not create $name")
        }
        // "wt": replace the whole file, not just its first bytes.
        activity.contentResolver.openOutputStream(target, "wt")!!.use {
            it.write(content.toByteArray(Charsets.UTF_8))
        }
    }

    private fun list(tree: Uri, prefix: String): List<String> =
        children(tree).keys.filter { it.startsWith(prefix) }.sorted()

    private fun delete(tree: Uri, name: String) {
        val id = children(tree)[name] ?: return
        DocumentsContract.deleteDocument(
            activity.contentResolver,
            DocumentsContract.buildDocumentUriUsingTree(tree, id),
        )
    }

    private companion object {
        const val PICK_FOLDER = 7101
        const val PICK_FILE = 7102
    }
}
