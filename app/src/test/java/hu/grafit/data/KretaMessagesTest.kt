package hu.grafit.data

import okhttp3.OkHttpClient
import okhttp3.mockwebserver.*
import org.json.JSONArray
import org.json.JSONObject
import org.junit.After
import org.junit.Before
import org.junit.Test
import org.junit.Assert.*
import java.util.Base64

private class MessageMemoryStore : StringStore {
    private val values = mutableMapOf<String, String>()
    override fun read(name: String) = values[name]
    override fun write(name: String, value: String) { values[name] = value }
    override fun clear() = values.clear()
}
class KretaMessagesTest {
    private val server = MockWebServer()
    private lateinit var client: KretaMessages
    private val recipient = MessageRecipient.parse(JSONObject("""{"azonosito":21,"kretaAzonosito":123456789012,"nev":"Teszt Tanár","tipus":{"kod":"TANAR","azonosito":1}}"""))
    @Before fun setup() {
        server.start()
        client = KretaMessages(OkHttpClient.Builder().followRedirects(false).build(), server.url("/api/v1/").toString(), "test-agent") { "token" }
    }
    @After fun finish() { server.shutdown() }
    private fun response(body: String) = MockResponse().setHeader("Content-Type", "application/json").setBody(body)
    private fun row(id: Int = 1, code: String = "BEERKEZETT", deleted: Boolean = false) = JSONObject().put("azonosito", id)
        .put("isElolvasva", false).put("isToroltElem", deleted).put("tipus", JSONObject().put("kod", code))
        .put("uzenet", JSONObject().put("azonosito", id + 100).put("feladoNev", "Tanár").put("targy", "Dolgozat")
            .put("szoveg", "<p>Teljes üzenet</p>").put("csatolmanyok", JSONArray().put(JSONObject().put("fajlNev", "feladat.pdf"))))
    @Test fun mailboxAndDetailUseMailboxIdAndNeverTruncateText() {
        server.enqueue(response(JSONArray().put(row()).toString()))
        server.enqueue(response(row().toString()))
        assertEquals(1, client.list().length())
        val detail = KretaMessage.parse(client.detail("1"), true)
        assertEquals("101", detail.messageId)
        assertTrue(detail.complete)
        assertEquals("<p>Teljes üzenet</p>", detail.text)
        assertEquals(listOf("feladat.pdf"), detail.attachments)
        assertEquals("/api/v1/kommunikacio/postaladaelemek/sajat", server.takeRequest().path)
        assertEquals("/api/v1/kommunikacio/postaladaelemek/1", server.takeRequest().path)
    }
    @Test fun recipientDirectoryUsesServerTypeAndPreservesLongIdentifiers() {
        server.enqueue(response("""[{"kod":"TANAR","azonosito":1}]"""))
        server.enqueue(response("""[{"kretaAzonosito":123456789012,"nev":"Teszt Tanár"},{"kretaAzonosito":4,"nev":"Törölt","isTorolt":true}]"""))
        val recipients = client.recipients()
        assertEquals(1, recipients.size)
        assertEquals(123456789012L, recipients.single().json().getLong("kretaAzonosito"))
        assertEquals("TANAR", recipients.single().typeCode)
        assertEquals("/api/v1/kommunikacio/cimezhetotipusok", server.takeRequest().path)
    }
    @Test fun sendUsesEscapedHtmlReplyIdAndNeverRetriesServerFailure() {
        val draft = MessageDraft(listOf(recipient), "Kérdés", "<script> & hello\nMásodik sor", "42")
        server.enqueue(MockResponse().setResponseCode(503).setHeader("Retry-After", "0"))
        try { client.send(draft, MessageLimits()); fail() } catch (_: MessageSendUncertain) { }
        assertEquals(1, server.requestCount)
        val request = server.takeRequest()
        val body = JSONObject(request.body.readUtf8())
        assertEquals("POST", request.method)
        assertEquals("Bearer token", request.getHeader("Authorization"))
        assertEquals(42L, body.getLong("elozoUzenetAzonosito"))
        assertEquals("<p>&lt;script&gt; &amp; hello<br>Második sor</p>", body.getString("szoveg"))
        assertEquals(123456789012L, body.getJSONArray("cimzettLista").getJSONObject(0).getLong("kretaAzonosito"))
    }
    @Test fun sendRejectsInvalidLimitsBeforeAnyNetworkCall() {
        val draft = MessageDraft(listOf(recipient), "Tárgy", "Szöveg")
        try { client.send(draft, MessageLimits(remaining = 0)); fail() } catch (_: IllegalArgumentException) { }
        try { draft.copy(recipients = listOf(recipient, recipient.copy(id = "other"))).payload(MessageLimits(oneRecipient = true)); fail() } catch (_: IllegalArgumentException) { }
        assertEquals(0, server.requestCount)
    }
    @Test fun unauthorizedRequestRefreshesOnceAndDraftRoundTrips() {
        var refreshed = false
        val recovering = KretaMessages(OkHttpClient(), server.url("/").toString(), "test") { rejected ->
            if (rejected != null) { assertEquals("old", rejected); refreshed = true; "new" } else "old"
        }
        server.enqueue(MockResponse().setResponseCode(401))
        server.enqueue(response("[]"))
        recovering.list()
        assertTrue(refreshed)
        assertEquals("Bearer old", server.takeRequest().getHeader("Authorization"))
        assertEquals("Bearer new", server.takeRequest().getHeader("Authorization"))
        val draft = MessageDraft(listOf(recipient), "Tárgy", "Szöveg", "42")
        assertEquals(draft, MessageDraft.parse(draft.json()))
    }
    @Test fun businessRejectionIsNotReportedAsASuccessfulSend() {
        server.enqueue(response("""{"hibakod":"UzenetKuldesEngedelyRule","uzenet":"Nincs jogosultság"}"""))
        try { client.send(MessageDraft(listOf(recipient), "Tárgy", "Szöveg"), MessageLimits()); fail() }
        catch (e: IllegalArgumentException) { assertTrue(e.message!!.contains("nem fogadta el")) }
        assertEquals(1, server.requestCount)
    }
    @Test fun forbiddenTeacherCategoryDoesNotFetchOrInventRecipients() {
        server.enqueue(response("[]"))
        try { client.recipients(); fail() } catch (_: java.io.IOException) { }
        assertEquals(1, server.requestCount)
    }
    @Test fun tokenRequestsNeverFollowRedirects() {
        server.enqueue(MockResponse().setResponseCode(302).setHeader("Location", server.url("/unexpected")))
        try { client.list(); fail() } catch (e: ApiFailure) { assertEquals(302, e.status) }
        assertEquals(1, server.requestCount)
    }
    @Test fun readReceiptUsesMailboxIdentifiers() {
        server.enqueue(MockResponse().setResponseCode(204))
        client.markRead("53")
        val request = server.takeRequest()
        assertEquals("/api/v1/kommunikacio/postaladaelemek/olvasott", request.path)
        assertEquals(53, JSONObject(request.body.readUtf8()).getJSONArray("postaladaElemAzonositoLista").getInt(0))
    }
    @Test fun notificationLedgerOnlyNotifiesNewIncomingMessages() {
        val tracker = NotificationTracker(MessageMemoryStore())
        val options = NotificationOptions(enabled = true)
        assertTrue(tracker.update("mailbox", JSONArray().put(row()), options).isEmpty())
        val changed = JSONArray().put(row()).put(row(2)).put(row(3, "ELKULDOTT")).put(row(4, deleted = true)).put(row(6).put("isElolvasva", true))
        val events = tracker.update("mailbox", changed, options)
        assertEquals(1, events.size)
        assertEquals(SchoolEventKind.Message, events.single().kind)
        assertEquals("Tanár", events.single().values["felado"])
        assertTrue(tracker.update("mailbox", changed, options).isEmpty())
        assertTrue(tracker.update("mailbox", JSONArray().put(row(5)), options.copy(categories = emptySet())).isEmpty())
    }
    @Test fun accountGuardAndFailedFetchPreserveMailboxCache() {
        val store = MessageMemoryStore()
        val token = "header." + Base64.getUrlEncoder().withoutPadding().encodeToString("""{"kreta:institute_code":"school","kreta:institute_user_id":"user"}""".toByteArray()) + ".sig"
        store.write("session", JSONObject().put("id_token", token).put("profile_key", "school:user").put("access_token", "access")
            .put("institute", "school").put("expires_at", Long.MAX_VALUE).toString())
        val api = KretaApi(store, OkHttpClient(), "test", messagingUrl = server.url("/").toString())
        server.enqueue(response(JSONArray().put(row()).toString()))
        assertEquals(1, api.getMailbox("school:user").size)
        server.enqueue(MockResponse().setResponseCode(503))
        try { api.getMailbox("school:user"); fail() } catch (_: ApiFailure) { }
        assertEquals("1", api.cachedMailbox().single().id)
        val before = server.requestCount
        try { api.sendMessage("different:account", MessageDraft(listOf(recipient), "Tárgy", "Szöveg")); fail() } catch (_: IllegalArgumentException) { }
        assertEquals(before, server.requestCount)
    }
}
