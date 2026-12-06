package hu.grafit.data

import okhttp3.OkHttpClient
import okhttp3.mockwebserver.MockResponse
import okhttp3.mockwebserver.MockWebServer
import okio.Buffer
import org.junit.Assert.*
import org.junit.Test
import java.io.File
import java.security.MessageDigest

class ApkDownloaderTest {
    private val payload = ByteArray(200_000) { (it % 251).toByte() }
    private val sha = MessageDigest.getInstance("SHA-256").digest(payload).joinToString("") { "%02x".format(it) }
    private fun downloader() = ApkDownloader(OkHttpClient(), allowedAsset = { true }, backoffMillis = 1)
    private fun target() = File(java.nio.file.Files.createTempDirectory("grafit-update").toFile(), "grafit-v9.9.9.apk")

    @Test fun downloadsVerifiesAndReportsProgress() {
        MockWebServer().use { server ->
            server.enqueue(MockResponse().setBody(Buffer().write(payload)))
            var last = 0L
            val file = downloader().download(AppRelease("v9.9.9", "", server.url("/a.apk").toString(), payload.size.toLong(), sha),
                target()) { done, _ -> last = done }
            assertArrayEquals(payload, file.readBytes())
            assertEquals(payload.size.toLong(), last)
        }
    }

    @Test fun resumesAPartialDownloadWithARangeRequest() {
        MockWebServer().use { server ->
            val target = target()
            File(target.path + ".part").writeBytes(payload.copyOfRange(0, 50_000))
            server.enqueue(MockResponse().setResponseCode(206).setBody(Buffer().write(payload.copyOfRange(50_000, payload.size))))
            val file = downloader().download(AppRelease("v9.9.9", "", server.url("/a.apk").toString(), payload.size.toLong(), sha), target)
            assertEquals("bytes=50000-", server.takeRequest().getHeader("Range"))
            assertArrayEquals(payload, file.readBytes())
        }
    }

    @Test fun retriesAfterAServerErrorAndRejectsAWrongDigest() {
        MockWebServer().use { server ->
            server.enqueue(MockResponse().setResponseCode(503))
            server.enqueue(MockResponse().setBody(Buffer().write(payload)))
            val ok = downloader().download(AppRelease("v9.9.9", "", server.url("/a.apk").toString(), payload.size.toLong(), sha), target())
            assertTrue(ok.isFile)
            repeat(3) { server.enqueue(MockResponse().setBody(Buffer().write(payload))) }
            val bad = AppRelease("v9.9.9", "", server.url("/a.apk").toString(), payload.size.toLong(), "0".repeat(64))
            assertTrue(runCatching { downloader().download(bad, target()) }.exceptionOrNull() is ApkDownloadException)
        }
    }

    @Test fun refusesAssetsOutsideTheOfficialRepository() {
        val release = AppRelease("v9.9.9", "", "https://evil.example/grafit.apk", 10, null)
        assertTrue(runCatching { ApkDownloader().download(release, target()) }.exceptionOrNull() is ApkDownloadException)
        assertEquals("grafit-v9.9.9.apk", updateApkName("v9.9.9"))
        assertEquals("grafit-.._x.apk", updateApkName("../x"))
    }
}
