package hu.grafit.data

import okhttp3.OkHttpClient
import okhttp3.Request
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.security.MessageDigest
import java.util.concurrent.TimeUnit

/** A download failure with a message that can be shown to the user as is. */
class ApkDownloadException(message: String, cause: Throwable? = null) : IOException(message, cause)

/**
 * Downloads a release APK from GitHub into the app's own storage.
 *
 * Reliability: a partial download is kept as `.part` and resumed with an HTTP Range request,
 * failed attempts are retried with a short back-off, and the finished file is checked against
 * the size and (when GitHub publishes it) the SHA-256 digest of the release asset.
 */
class ApkDownloader(
    private val http: OkHttpClient = OkHttpClient.Builder().connectTimeout(20, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS).followSslRedirects(false).build(),
    private val allowedAsset: (String) -> Boolean = ::isGrafitReleaseAsset,
    private val attempts: Int = 3,
    private val backoffMillis: Long = 1500
) {
    /**
     * Downloads [release] to [target] and returns it. [onProgress] gets the bytes on disk and the
     * expected total. [cancelled] is polled between chunks; when it returns true the download stops
     * with [java.util.concurrent.CancellationException] and the partial file is kept for a resume.
     */
    fun download(release: AppRelease, target: File, cancelled: () -> Boolean = { false },
                 onProgress: (Long, Long) -> Unit = { _, _ -> }): File {
        if (!allowedAsset(release.assetUrl)) throw ApkDownloadException("A frissítés nem a hivatalos Grafit GitHub-kiadásból származik.")
        target.parentFile?.mkdirs()
        if (target.isFile && target.length() == release.size && matchesDigest(target, release.sha256)) {
            onProgress(release.size, release.size); return target
        }
        target.delete()
        val part = File(target.path + ".part")
        if (part.length() > release.size) part.delete()
        var lastError: IOException? = null
        for (attempt in 1..attempts) {
            if (cancelled()) throw java.util.concurrent.CancellationException()
            try {
                fetch(release, part, cancelled, onProgress)
                if (part.length() != release.size) {
                    part.delete()
                    throw ApkDownloadException("A letöltött fájl mérete nem egyezik a kiadáséval.")
                }
                if (!matchesDigest(part, release.sha256)) {
                    part.delete()
                    throw ApkDownloadException("A letöltött APK ellenőrzőösszege nem egyezik. A fájl sérült, próbáld újra.")
                }
                if (!part.renameTo(target)) throw ApkDownloadException("A letöltött frissítés nem menthető.")
                return target
            } catch (e: java.util.concurrent.CancellationException) {
                throw e
            } catch (e: IOException) {
                lastError = e
                if (attempt < attempts) Thread.sleep(backoffMillis * attempt)
            }
        }
        throw lastError as? ApkDownloadException
            ?: ApkDownloadException("A frissítés letöltése nem sikerült. Ellenőrizd az internetkapcsolatot, és próbáld újra.", lastError)
    }

    private fun fetch(release: AppRelease, part: File, cancelled: () -> Boolean, onProgress: (Long, Long) -> Unit) {
        val offset = part.length().takeIf { it in 1 until release.size } ?: 0L
        if (offset == 0L) part.delete()
        val request = Request.Builder().url(release.assetUrl)
            .header("Accept", "application/octet-stream")
            .header("User-Agent", "Grafit-Android-Updater")
            .apply { if (offset > 0) header("Range", "bytes=$offset-") }
            .build()
        http.newCall(request).execute().use { response ->
            if (response.code == 416) { part.delete(); throw IOException("Range not satisfiable") }
            if (!response.isSuccessful) throw IOException("HTTP ${response.code}")
            val append = offset > 0 && response.code == 206
            if (!append) part.delete()
            val body = response.body ?: throw IOException("Empty body")
            var written = if (append) offset else 0L
            onProgress(written, release.size)
            body.byteStream().use { input ->
                FileOutputStream(part, append).use { output ->
                    val buffer = ByteArray(64 * 1024)
                    while (true) {
                        if (cancelled()) throw java.util.concurrent.CancellationException()
                        val read = input.read(buffer)
                        if (read == -1) break
                        written += read
                        if (written > release.size) throw ApkDownloadException("A letöltött fájl nagyobb a vártnál.")
                        output.write(buffer, 0, read)
                        onProgress(written, release.size)
                    }
                    output.fd.sync()
                }
            }
        }
    }

    private fun matchesDigest(file: File, sha256: String?): Boolean {
        if (sha256 == null) return true
        val digest = MessageDigest.getInstance("SHA-256")
        FileInputStream(file).use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) { val read = input.read(buffer); if (read == -1) break; digest.update(buffer, 0, read) }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }.equals(sha256, ignoreCase = true)
    }
}

/** The cache file name for a release tag, limited to safe characters. */
fun updateApkName(version: String): String = "grafit-" + version.replace(Regex("[^A-Za-z0-9._-]"), "_").take(60) + ".apk"
