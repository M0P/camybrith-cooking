package app.toque

import android.content.Context
import app.toque.core.update.Releases
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

/** Repository chosen on the updater screen (AP2): « my repo » by default, choice persisted. */
@RunWith(RobolectricTestRunner::class)
@Config(sdk = [28])
class UpdateRepoPrefsTest {

    private val context: Context get() = RuntimeEnvironment.getApplication()

    @Before
    fun clearPrefs() {
        @Suppress("DEPRECATION")
        context.getSharedPreferences("toque", Context.MODE_MULTI_PROCESS).edit().clear().commit()
    }

    @Test
    fun updateRepoDefaultsToMyRepo() {
        assertEquals(Releases.MY_REPO, Prefs(context).updateRepo)
    }

    @Test
    fun updateRepoStoresTheSelectedRepository() {
        Prefs(context).updateRepo = Releases.REPO
        assertEquals(Releases.REPO, Prefs(context).updateRepo)

        Prefs(context).updateRepo = Releases.MY_REPO
        assertEquals(Releases.MY_REPO, Prefs(context).updateRepo)
    }
}
