package hu.grafit.data

import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody
import okio.BufferedSink
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener
import java.io.IOException

/** Endpoint and DTO reference: blazsmaster/kreta.js (MIT), see ATTRIBUTION.md. */
data class MessageRecipient(val id: String, val name: String, val typeCode: String, val raw: String) {
    val key: String get() = "$typeCode:$id"
    fun json() = JSONObject(raw)
    companion object {
        fun parse(j: JSONObject): MessageRecipient {
            val id = j.text("kretaAzonosito").ifBlank { j.text("azonosito") }
            require(id.isNotBlank() && j.text("nev").isNotBlank()) { "Hiányos címzettadatok." }
            return MessageRecipient(id, j.text("nev"), j.optJSONObject("tipus")?.text("kod").orEmpty(), j.toString())
        }
    }
}
data class KretaMessage(val id: String, val messageId: String, val subject: String, val sender: String, val senderTitle: String,
                        val date: String, val text: String, val read: Boolean, val sent: Boolean, val deleted: Boolean,
                        val recipients: List<MessageRecipient>, val attachments: List<String>, val complete: Boolean = false) {
    companion object {
        fun parse(j: JSONObject, complete: Boolean = false): KretaMessage {
            val message = j.getJSONObject("uzenet")
            val id = j.text("azonosito"); require(id.isNotBlank()) { "Hiányzó üzenetazonosító." }
            return KretaMessage(id, message.text("azonosito"), message.text("targy"), message.text("feladoNev"),
                message.text("feladoTitulus"), message.text("kuldesDatum"), message.text("szoveg"), j.optBoolean("isElolvasva"),
                j.optJSONObject("tipus")?.text("kod") in setOf("ELKULDOTT", "KIMENO"), j.optBoolean("isToroltElem"),
                message.optJSONArray("cimzettLista")?.objects().orEmpty().mapNotNull { runCatching { MessageRecipient.parse(it) }.getOrNull() },
                message.optJSONArray("csatolmanyok")?.objects().orEmpty().map { it.text("fajlNev") }, complete)
        }
    }
}
data class MessageLimits(val oneRecipient: Boolean = false, val remaining: Int? = null) {
    companion object { fun parse(j: JSONObject) = MessageLimits(j.optBoolean("isCsakEgyCimzettLehet"),
        if (j.optBoolean("isKuldhetoUzenetekSzamaKorlatozvaVan")) j.optInt("kuldhetoUzenetekSzamaMegMa", 0).coerceAtLeast(0) else null) }
}
data class MessageDraft(val recipients: List<MessageRecipient> = emptyList(), val subject: String = "", val text: String = "", val replyTo: String? = null) {
    fun json() = JSONObject().put("recipients", JSONArray(recipients.map { it.json() })).put("subject", subject).put("text", text).put("replyTo", replyTo).toString()
    fun payload(limits: MessageLimits): JSONObject {
        require(subject.isNotBlank() && subject.length <= 250) { "Adj meg legfeljebb 250 karakteres tárgyat." }
        require(text.isNotBlank() && text.length <= 20000) { "Az üzenet 1–20 000 karakter hosszú lehet." }
        require(recipients.isNotEmpty() && recipients.size <= 50 && recipients.distinctBy { it.key }.size == recipients.size) { "Válassz címzettet." }
        require(!limits.oneRecipient || recipients.size == 1) { "A KRÉTA ennél a fióknál csak egy címzettet enged." }
        require(limits.remaining == null || limits.remaining > 0) { "A mai üzenetküldési keret elfogyott." }
        return JSONObject().put("targy", subject.trim()).put("szoveg", messageHtml(text)).put("cimzettLista", JSONArray(recipients.map { it.json() }))
            .put("csatolmanyok", JSONArray()).apply { replyTo?.toLongOrNull()?.let { put("elozoUzenetAzonosito", it) } }
    }
    companion object {
        fun parse(value: String?): MessageDraft = runCatching {
            val j = JSONObject(value ?: "{}")
            MessageDraft(j.optJSONArray("recipients")?.objects().orEmpty().map(MessageRecipient::parse), j.text("subject").take(250),
                j.text("text").take(20000), j.text("replyTo").takeIf { it.isNotBlank() })
        }.getOrDefault(MessageDraft())
    }
}
internal fun messageHtml(value: String): String = "<p>" + value.replace("&", "&amp;").replace("<", "&lt;")
    .replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&#39;").replace("\n", "<br>") + "</p>"

class MessageSendUncertain : IOException("Nem érkezett biztos visszaigazolás. Küldés előtt frissítsd az Elküldött mappát, mert az üzenet megérkezhetett. A piszkozat megmaradt.")

/** All calls are made inside KretaApi's account lock. No redirects, POST retries or token-bearing external links. */
internal class KretaMessages(private val http: OkHttpClient, private val baseUrl: String,
                             private val userAgent: String, private val access: (String?) -> String) {
    private val reading = http.newBuilder().followRedirects(false).followSslRedirects(false).build()
    private val sending = reading.newBuilder().retryOnConnectionFailure(false).followRedirects(false).followSslRedirects(false).build()
    private fun request(path: String, body: JSONObject? = null): String {
        fun execute(token: String): Pair<Int, String> {
            val builder = Request.Builder().url(baseUrl.trimEnd('/') + "/" + path).header("Authorization", "Bearer $token")
                .header("User-Agent", userAgent).header("X-Uzenet-Lokalizacio", "hu-HU").header("Accept", "application/json")
            if (body != null) {
                val bytes = body.toString().toByteArray(Charsets.UTF_8)
                builder.post(object : RequestBody() {
                    override fun contentType() = "application/json; charset=utf-8".toMediaType()
                    override fun contentLength() = bytes.size.toLong()
                    override fun isOneShot() = true
                    override fun writeTo(sink: BufferedSink) { sink.write(bytes) }
                })
            }
            return (if (body != null) sending else reading).newCall(builder.build()).execute().use { it.code to it.body.orEmpty() }
        }
        val token = access(null)
        var response = execute(token)
        if (response.first == 401) response = execute(access(token))
        if (response.first !in 200..299) throw ApiFailure(response.first)
        return response.second
    }
    private fun okhttp3.ResponseBody?.orEmpty() = this?.string() ?: ""
    fun list(): JSONArray = JSONTokener(request("kommunikacio/postaladaelemek/sajat")).nextValue().let {
        when (it) { is JSONArray -> it; is JSONObject -> it.optJSONArray("items") ?: it.optJSONArray("elemek") ?: throw IOException("Érvénytelen üzenetlista."); else -> throw IOException("Érvénytelen üzenetlista.") }
    }.also { it.objects().forEach { row -> KretaMessage.parse(row) } }
    fun detail(id: String): JSONObject {
        require(id.matches(Regex("[A-Za-z0-9-]+"))) { "Érvénytelen üzenetazonosító." }
        return JSONObject(request("kommunikacio/postaladaelemek/$id")).also { KretaMessage.parse(it, true) }
    }
    fun markRead(id: String) {
        val number = id.toLongOrNull() ?: return
        request("kommunikacio/postaladaelemek/olvasott", JSONObject().put("isOlvasott", true).put("postaladaElemAzonositoLista", JSONArray().put(number)))
    }
    fun recipients(): List<MessageRecipient> {
        val types = JSONArray(request("kommunikacio/cimezhetotipusok")).objects()
        val type = types.firstOrNull { it.text("kod") == "TANAR" } ?: throw IOException("A KRÉTA ehhez a fiókhoz nem engedélyezett tanári üzenetküldést.")
        return JSONArray(request("kreta/alkalmazottak/tanar")).objects().filterNot { it.optBoolean("isTorolt") }.map { teacher ->
            val id = teacher.getLong("kretaAzonosito")
            MessageRecipient.parse(JSONObject().put("azonosito", teacher.opt("azonosito") ?: id).put("kretaAzonosito", id)
                .put("nev", teacher.getString("nev")).put("tipus", type))
        }.distinctBy { it.key }.sortedBy { it.name }
    }
    fun limits() = MessageLimits.parse(JSONObject(request("kommunikacio/uzenetek/kuldhetok/korlat")))
    fun send(draft: MessageDraft, limits: MessageLimits) {
        val body = draft.payload(limits)
        try {
            val response = request("kommunikacio/uzenetek", body)
            if (response.trimStart().startsWith("{")) {
                val result = runCatching { JSONObject(response) }.getOrElse { throw MessageSendUncertain() }
                require(result.text("hibakod").isBlank() && result.text("hibaAzonosito").isBlank() &&
                    (!result.has("isSikeres") || result.optBoolean("isSikeres")) &&
                    (!result.has("sikeres") || result.optBoolean("sikeres")) &&
                    (result.optJSONArray("hibak")?.length() ?: 0) == 0) {
                    "A KRÉTA nem fogadta el az üzenetet. Ellenőrizd a jogosultságot és a napi küldési keretet. A piszkozat megmaradt."
                }
            }
        }
        catch (e: ApiFailure) { if (e.status >= 500) throw MessageSendUncertain(); throw e }
        catch (e: IOException) { throw MessageSendUncertain() }
    }
}
