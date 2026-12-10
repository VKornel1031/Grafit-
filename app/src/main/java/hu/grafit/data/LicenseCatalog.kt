package hu.grafit.data

import org.json.JSONObject

internal data class LicenseDocument(val title: String, val file: String)
internal data class LicensedComponent(
    val id: String, val name: String, val version: String, val license: String,
    val scopes: List<String>, val website: String, val note: String, val documents: List<LicenseDocument>
)

internal fun parseLicenseCatalog(text: String): List<LicensedComponent> {
    val list = JSONObject(text).getJSONArray("components")
    return (0 until list.length()).map { index ->
        val item = list.getJSONObject(index)
        val scopes = item.getJSONArray("scopes")
        val docs = item.getJSONArray("documents")
        LicensedComponent(item.getString("id"), item.getString("name"), item.getString("version"),
            item.getString("license"), (0 until scopes.length()).map(scopes::getString),
            item.optString("website"), item.optString("note"), (0 until docs.length()).map {
                val doc = docs.getJSONObject(it)
                val file = doc.getString("file")
                require(Regex("texts/[a-f0-9]{64}\\.txt").matches(file)) { "Invalid licence asset path" }
                LicenseDocument(doc.getString("title"), file)
            }).also { require(it.documents.isNotEmpty()) { "Missing licence text: ${it.id}" } }
    }.also { require(it.map(LicensedComponent::id).distinct().size == it.size) }
}
