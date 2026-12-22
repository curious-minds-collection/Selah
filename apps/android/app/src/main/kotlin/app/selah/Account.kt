package app.selah

import android.app.Activity
import android.content.Context
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.outlined.AccountCircle
import androidx.compose.material3.Icon
import androidx.compose.ui.Alignment
import androidx.compose.ui.draw.clip
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.sp
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.height
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.TextButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.unit.dp
import androidx.credentials.ClearCredentialStateRequest
import androidx.credentials.CredentialManager
import androidx.credentials.CustomCredential
import androidx.credentials.GetCredentialRequest
import com.google.android.libraries.identity.googleid.GetSignInWithGoogleOption
import com.google.android.libraries.identity.googleid.GoogleIdTokenCredential
import kotlinx.coroutines.launch

/**
 * Optional Google sign-in. The identity stays in this app's private preferences; there is no server and
 * nothing in the app requires it. Cancellations and failures are silent.
 * Sign-in is available only when a web client ID is set via the `selahGoogleClientId` Gradle property.
 */
class AccountStore(context: Context) {
    private val prefs = context.getSharedPreferences("selah_account", Context.MODE_PRIVATE)
    var id by mutableStateOf(prefs.getString("id", null)); private set
    var name by mutableStateOf(prefs.getString("name", null)); private set

    val isSignedIn get() = id != null

    /** The sign-in provider gives no usable photo here, so signed-in users get their initial. */
    val initial: String? get() = name?.trim()?.firstOrNull()?.uppercase()
    val googleConfigured get() = BuildConfig.GOOGLE_CLIENT_ID.isNotBlank()

    suspend fun signIn(activity: Activity) {
        if (!googleConfigured) return
        try {
            val option = GetSignInWithGoogleOption.Builder(BuildConfig.GOOGLE_CLIENT_ID).build()
            val result = CredentialManager.create(activity)
                .getCredential(activity, GetCredentialRequest.Builder().addCredentialOption(option).build())
            val c = result.credential
            if (c is CustomCredential && c.type == GoogleIdTokenCredential.TYPE_GOOGLE_ID_TOKEN_CREDENTIAL) {
                val g = GoogleIdTokenCredential.createFrom(c.data)
                id = g.id; name = g.displayName
                prefs.edit().putString("id", id).putString("name", name).apply()
            }
        } catch (_: Exception) {
        }
    }

    suspend fun signOut(context: Context) {
        id = null; name = null
        prefs.edit().clear().apply()
        try { CredentialManager.create(context).clearCredentialState(ClearCredentialStateRequest()) } catch (_: Exception) {}
    }
}

/** Profile icon: the user's initial in a filled circle when signed in, an outline person otherwise. */
@Composable
fun Avatar(account: AccountStore, size: Dp, p: Palette, description: String) {
    if (account.isSignedIn) {
        Box(Modifier.size(size).clip(CircleShape).background(p.accent).semantics { contentDescription = description },
            contentAlignment = Alignment.Center) {
            val letter = account.initial
            if (letter != null) Text(letter, fontFamily = FontFamily.Serif, fontWeight = FontWeight.SemiBold,
                fontSize = (size.value * 0.5f).sp, color = p.background)
            else Icon(Icons.Filled.Person, null, Modifier.size(size * 0.55f), tint = p.background)
        }
    } else {
        Icon(Icons.Outlined.AccountCircle, description, Modifier.size(size), tint = p.text)
    }
}

@Composable
fun AccountDialog(state: AppState, p: Palette, activity: Activity?) {
    val account = state.account
    val scope = rememberCoroutineScope()
    AlertDialog(
        onDismissRequest = { state.showAccount = false },
        containerColor = p.background,
        title = {
            Text(if (account.isSignedIn) account.name ?: "Signed in" else "Sign in (optional)",
                fontFamily = FontFamily.Serif, color = p.text)
        },
        text = {
            Column {
                if (account.isSignedIn) {
                    Avatar(account, 56.dp, p, "Account")
                    Spacer(Modifier.height(12.dp))
                }
                if (!account.isSignedIn && !account.googleConfigured) {
                    Text("Sign-in isn’t available in this build.", color = p.secondary)
                    Spacer(Modifier.height(8.dp))
                }
                Text("Selah works fully without an account. Today’s verse, saved verses and reminders stay free, " +
                    "offline and on this device.", color = p.secondary)
            }
        },
        confirmButton = {
            if (account.isSignedIn) {
                TextButton(onClick = { scope.launch { account.signOut(state.appContext) } }) { Text("Sign out", color = p.text) }
            } else if (account.googleConfigured && activity != null) {
                TextButton(onClick = { scope.launch { account.signIn(activity) } }) { Text("Sign in with Google", color = p.text) }
            }
        },
        dismissButton = { TextButton(onClick = { state.showAccount = false }) { Text("Done", color = p.secondary) } },
    )
}
