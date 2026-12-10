package hu.grafit.ui

import androidx.activity.ComponentActivity
import androidx.compose.ui.test.*
import androidx.compose.ui.test.junit4.createAndroidComposeRule
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import androidx.test.ext.junit.runners.AndroidJUnit4

@RunWith(AndroidJUnit4::class)
class GrafitFlowTest {
    @get:Rule val compose = createAndroidComposeRule<ComponentActivity>()
    @Test fun demoNavigationAndCustomizationWork() {
        val vm = GrafitViewModel(compose.activity.application, checkUpdatesOnStart = false)
        compose.runOnUiThread { vm.startDemo() }
        compose.setContent { GrafitApp(vm) }
        compose.onNodeWithText("Bemutató mód · mintaadatok").assertIsDisplayed()
        compose.onAllNodesWithText("Órarend").onFirst().assertExists()
        compose.onNodeWithText("Jegyek").performClick()
        compose.onNodeWithText("Jegyeid").assertIsDisplayed()
        compose.onNodeWithText("Hiányzások").performClick()
        compose.onNodeWithText("Igazolatlan").assertIsDisplayed()
        compose.onNodeWithContentDescription("Profil megnyitása").performClick()
        compose.onNode(hasScrollAction() and hasAnyDescendant(hasText("Beállítások")))
            .performTouchInput { swipeUp() }
        compose.onNodeWithText("Beállítások").performScrollTo().performClick()
        compose.onNodeWithText("Beállítás keresése").assertIsDisplayed()
        compose.onNodeWithText("Megjelenés").performClick()
        compose.onNodeWithText("Sötét").performClick()
        compose.onNodeWithText("Sötét").assertIsSelected()
    }

    @Test fun profileNameAndSettingsSurviveRecreation() {
        val vm = GrafitViewModel(compose.activity.application, checkUpdatesOnStart = false)
        val profiles = hu.grafit.data.ProfileStore(compose.activity.application)
        val original = profiles.read("demo")
        val appearance = vm.appearance
        try {
            compose.runOnUiThread { vm.startDemo() }
            compose.setContent { GrafitApp(vm) }
            compose.onNodeWithContentDescription("Profil megnyitása").performClick()
            compose.onNode(hasScrollAction() and hasAnyDescendant(hasText("Beállítások")))
                .performTouchInput { swipeUp() }
            compose.onNodeWithContentDescription("Név szerkesztése").performClick()
            compose.onNodeWithText("Megjelenített név").performTextReplacement("Teszt Elek")
            compose.onNodeWithText("Név mentése").performScrollTo().performClick()
            compose.waitUntil(timeoutMillis = 15_000) { !vm.busy && vm.profile.displayName == "Teszt Elek" }
            compose.runOnIdle {
                vm.customize(vm.appearance.copy(mode = "dark", refreshRate = 60, pillToolbar = true,
                    pillNavigation = true, cardStyle = "elevated", textScale = 1.2f,
                    customCss = ":root { --grafit-grade-5: #12AB34; }"))
                val restored = GrafitViewModel(compose.activity.application, checkUpdatesOnStart = false)
                restored.startDemo()
                org.junit.Assert.assertEquals("Teszt Elek", restored.profile.displayName)
                org.junit.Assert.assertEquals("dark", restored.appearance.mode)
                org.junit.Assert.assertEquals(60, restored.appearance.refreshRate)
                org.junit.Assert.assertTrue(restored.appearance.pillToolbar)
                org.junit.Assert.assertTrue(restored.appearance.pillNavigation)
                org.junit.Assert.assertEquals("elevated", restored.appearance.cardStyle)
                org.junit.Assert.assertEquals(1.2f, restored.appearance.textScale)
                org.junit.Assert.assertEquals("#12AB34", ThemeCss.parse(restored.appearance.customCss)["grade-5"])
            }
        } finally {
            profiles.save("demo", original)
            compose.runOnIdle { vm.customize(appearance) }
        }
    }

    @Test fun welcomeLaunchesKretaLoginWithoutDemoButton() {
        val vm = GrafitViewModel(compose.activity.application, checkUpdatesOnStart = false)
        androidx.test.espresso.intent.Intents.init()
        try {
            val target = androidx.test.espresso.intent.matcher.IntentMatchers.hasComponent(hu.grafit.KretaLoginActivity::class.java.name)
            androidx.test.espresso.intent.Intents.intending(target)
                .respondWith(android.app.Instrumentation.ActivityResult(android.app.Activity.RESULT_CANCELED, null))
            compose.setContent { GrafitApp(vm) }
            compose.onNodeWithText("Kipróbálom mintaadatokkal").assertDoesNotExist()
            compose.onNodeWithText("Bejelentkezés KRÉTA-fiókkal").performScrollTo().performClick()
            androidx.test.espresso.intent.Intents.intended(target)
        } finally {
            androidx.test.espresso.intent.Intents.release()
        }
    }
    @Test fun aboutIsAFullPageWithIdentityAndBuildChannel() {
        val vm = GrafitViewModel(compose.activity.application, checkUpdatesOnStart = false)
        compose.runOnUiThread { vm.startDemo() }
        compose.setContent { GrafitApp(vm) }
        compose.onNodeWithContentDescription("Profil megnyitása").performClick()
        compose.onNode(hasScrollAction() and hasAnyDescendant(hasText("Beállítások")))
            .performTouchInput { swipeUp() }
        compose.onNodeWithText("Beállítások").performScrollTo().performClick()
        compose.onNodeWithText("A Grafitról").performScrollTo().performClick()
        compose.onNodeWithContentDescription("Grafit alkalmazásikon").assertIsDisplayed()
        compose.onNodeWithText("Grafit").assertIsDisplayed()
        compose.onNodeWithText("${hu.grafit.BuildConfig.VERSION_NAME} · build ${hu.grafit.BuildConfig.VERSION_CODE}").assertIsDisplayed()
        compose.onNodeWithText(hu.grafit.BuildConfig.BUILD_CHANNEL_LABEL).assertIsDisplayed()
        compose.onNodeWithText("Developer beta").assertDoesNotExist()
        compose.onNodeWithText("Stable version").assertDoesNotExist()
        compose.onNodeWithText("Made By Kodi ❤️").assertIsDisplayed()
        compose.onNodeWithText("Licenc és közreműködők").performScrollTo().performClick()
        compose.onNodeWithText("Licencek és közreműködők").assertIsDisplayed()
        compose.onNodeWithText("Keresés név, verzió vagy licenc alapján").assertIsDisplayed()
        compose.onNodeWithContentDescription("Licencek bezárása").performClick()
        compose.onNodeWithContentDescription("Vissza").performClick()
        compose.onNodeWithText("Beállítás keresése").assertIsDisplayed()
    }

}
