package hu.grafit.data

import org.json.JSONArray
import org.junit.Assert.*
import org.junit.Test
import java.io.File
import java.security.MessageDigest

class LicenseCatalogTest {
    private val app = if (File("src/main/assets").isDirectory) File(".") else File("app")
    private val assets = File(app, "src/main/assets/open_source")
    private val components get() = parseLicenseCatalog(File(assets, "catalog.json").readText())

    @Test fun everyListedComponentHasCompleteOfflineTextsWithMatchingHashes() {
        assertTrue(components.size > 270)
        components.forEach { component ->
            assertTrue(component.id, component.license.isNotBlank())
            component.documents.forEach { document ->
                val file = File(assets, document.file)
                assertTrue("Missing licence for ${component.id}", file.isFile)
                val bytes = file.readBytes()
                assertTrue(document.file, bytes.size >= 10)
                val hash = MessageDigest.getInstance("SHA-256").digest(bytes).joinToString("") { "%02x".format(it) }
                assertEquals(hash, file.nameWithoutExtension)
            }
        }
        assertTrue(components.any { it.id == "reference:firka" && "runtime" in it.scopes })
        assertTrue(components.any { it.id == "tool:gradle" && "build-tool" in it.scopes })
    }

    @Test fun allResolvedRuntimeBuildAndTestDependenciesAreCovered() {
        val inventory = File(app.canonicalFile.parentFile, "licenses/dependencies.json")
        val dependencies = JSONArray(inventory.readText())
        val indexed = components.associateBy { it.id }
        assertTrue(dependencies.length() > 270)
        for (i in 0 until dependencies.length()) {
            val dependency = dependencies.getJSONObject(i)
            val id = dependency.getString("coordinate")
            val component = requireNotNull(indexed[id]) { "Missing component: $id" }
            val scopes = dependency.getJSONArray("scopes")
            for (s in 0 until scopes.length()) assertTrue(id, scopes.getString(s) in component.scopes)
        }
    }
}
