package ir.salamlang.host

import android.app.Activity
import android.app.KeyguardManager
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.os.Build
import android.os.CancellationSignal
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyInfo
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyFactory
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.PrivateKey
import java.security.ProviderException
import java.security.Signature
import java.security.UnrecoverableKeyException
import java.security.spec.ECGenParameterSpec
import java.util.concurrent.Executors

/* Every answer about a key is read back from Android: what was asked for proves nothing. */
@android.annotation.TargetApi(23)
object Keystore {
    private const val CREATED = 250
    private const val SIGNED = 251

    private const val STORE = "AndroidKeyStore"
    private const val PREFIX = "salam.key."

    private const val IDLE = 0
    private const val WAITING = 1
    private const val READY = 2
    private const val CANCELLED = 3
    private const val DENIED = 4
    private const val NO_HARDWARE = 5
    private const val EXISTS = 6
    private const val MISSING = 7
    private const val LOCKED = 8
    private const val INVALIDATED = 9
    private const val FAILED = 10
    private const val CANNOT_CONFIRM = 11

    private const val UNKNOWN = 0
    private const val SOFTWARE = 1
    private const val HARDWARE = 2
    private const val SECURE_ELEMENT = 3

    private val lock = Any()
    private val worker by lazy { Executors.newSingleThreadExecutor() }
    private var createState = IDLE
    private var signState = IDLE
    private var signing = 0
    private var signature = ""

    private fun store(): KeyStore = KeyStore.getInstance(STORE).apply { load(null) }

    @JvmStatic
    fun supported(): Boolean = Build.VERSION.SDK_INT >= 23

    @JvmStatic
    fun level(): Int {
        val p = Host.activity?.packageManager ?: return UNKNOWN
        return when {
            Build.VERSION.SDK_INT >= 28 && p.hasSystemFeature(PackageManager.FEATURE_STRONGBOX_KEYSTORE) -> SECURE_ELEMENT
            Build.VERSION.SDK_INT >= 31 && p.hasSystemFeature(PackageManager.FEATURE_HARDWARE_KEYSTORE) -> HARDWARE
            else -> UNKNOWN
        }
    }

    @JvmStatic
    @Suppress("DEPRECATION")
    fun canConfirm(): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < 29) return false
        return try {
            val m = a.getSystemService(BiometricManager::class.java) ?: return false
            val r =
                if (Build.VERSION.SDK_INT >= 30) {
                    m.canAuthenticate(
                        BiometricManager.Authenticators.BIOMETRIC_STRONG or BiometricManager.Authenticators.DEVICE_CREDENTIAL,
                    )
                } else {
                    m.canAuthenticate()
                }
            r == BiometricManager.BIOMETRIC_SUCCESS
        } catch (e: Exception) {
            false
        }
    }

    @JvmStatic
    fun createState(): Int = synchronized(lock) { createState }

    @JvmStatic
    fun signState(): Int = synchronized(lock) { signState }

    @JvmStatic
    fun signature(): String = synchronized(lock) { signature }

    @JvmStatic
    fun create(
        name: String,
        software: Boolean,
        confirm: Boolean,
    ): Boolean {
        synchronized(lock) {
            if (createState == WAITING) return false
            createState = WAITING
        }
        worker.execute {
            val r =
                try {
                    make(PREFIX + name, software, confirm)
                } catch (e: Exception) {
                    FAILED
                }
            synchronized(lock) { createState = r }
            Host.nativeDevice(CREATED)
        }
        return true
    }

    private fun make(
        alias: String,
        software: Boolean,
        confirm: Boolean,
    ): Int {
        val ks = store()
        if (ks.containsAlias(alias)) return EXISTS
        if (confirm && !canConfirm()) return CANNOT_CONFIRM
        var kept = false
        try {
            generate(ks, alias, confirm)
            val key = ks.getKey(alias, null) as? PrivateKey ?: return FAILED
            if (levelOf(infoOf(key)) < HARDWARE && !software) return NO_HARDWARE
            kept = true
            return READY
        } finally {
            if (!kept) ks.deleteEntry(alias)
        }
    }

    private fun generate(
        ks: KeyStore,
        alias: String,
        confirm: Boolean,
    ) {
        if (level() == SECURE_ELEMENT) {
            try {
                generate(alias, confirm, true)
                return
            } catch (e: ProviderException) {
                ks.deleteEntry(alias)
            }
        }
        generate(alias, confirm, false)
    }

    private fun generate(
        alias: String,
        confirm: Boolean,
        strong: Boolean,
    ) {
        val b =
            KeyGenParameterSpec
                .Builder(alias, KeyProperties.PURPOSE_SIGN)
                .setDigests(KeyProperties.DIGEST_SHA256)
                .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
        if (confirm) {
            b.setUserAuthenticationRequired(true)
            if (Build.VERSION.SDK_INT >= 30) {
                b.setUserAuthenticationParameters(0, KeyProperties.AUTH_BIOMETRIC_STRONG or KeyProperties.AUTH_DEVICE_CREDENTIAL)
            }
        }
        if (strong && Build.VERSION.SDK_INT >= 28) b.setIsStrongBoxBacked(true)
        /* Keys made with this on Android 12 to 14 can be lost, so those versions rely on locked() alone. */
        if (Build.VERSION.SDK_INT >= 35) b.setUnlockedDeviceRequired(true)
        val g = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, STORE)
        g.initialize(b.build())
        g.generateKeyPair()
    }

    private fun infoOf(key: PrivateKey): KeyInfo = KeyFactory.getInstance(key.algorithm, STORE).getKeySpec(key, KeyInfo::class.java)

    @Suppress("DEPRECATION")
    private fun levelOf(info: KeyInfo): Int {
        if (Build.VERSION.SDK_INT < 31) return if (info.isInsideSecureHardware) HARDWARE else SOFTWARE
        return when (info.securityLevel) {
            KeyProperties.SECURITY_LEVEL_STRONGBOX -> SECURE_ELEMENT
            KeyProperties.SECURITY_LEVEL_TRUSTED_ENVIRONMENT, KeyProperties.SECURITY_LEVEL_UNKNOWN_SECURE -> HARDWARE
            KeyProperties.SECURITY_LEVEL_SOFTWARE -> SOFTWARE
            else -> UNKNOWN
        }
    }

    private fun locked(a: Activity): Boolean = (a.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager)?.isDeviceLocked ?: true

    @JvmStatic
    fun sign(
        name: String,
        message: String,
        reason: String,
    ): Boolean {
        val a = Host.activity ?: return false
        val data =
            try {
                Base64.decode(message, Base64.NO_WRAP)
            } catch (e: IllegalArgumentException) {
                return false
            }
        val turn =
            synchronized(lock) {
                if (signState == WAITING) return false
                signState = WAITING
                signature = ""
                ++signing
            }
        worker.execute {
            attempt(turn) {
                if (locked(a)) return@attempt finish(turn, LOCKED)
                val key = store().getKey(PREFIX + name, null) as? PrivateKey ?: return@attempt finish(turn, MISSING)
                val s = Signature.getInstance("SHA256withECDSA")
                s.initSign(key)
                if (infoOf(key).isUserAuthenticationRequired) {
                    if (Build.VERSION.SDK_INT >= 29) ask(a, turn, s, data, reason) else finish(turn, CANNOT_CONFIRM)
                } else {
                    complete(turn, s, data)
                }
            }
        }
        return true
    }

    private fun attempt(
        turn: Int,
        work: () -> Unit,
    ) {
        try {
            work()
        } catch (e: KeyPermanentlyInvalidatedException) {
            finish(turn, INVALIDATED)
        } catch (e: UnrecoverableKeyException) {
            /* Android reports an invalidated key this way with no cause, and a failing service with one. */
            finish(turn, if (e.cause == null) INVALIDATED else FAILED)
        } catch (e: Exception) {
            finish(turn, if (Host.activity?.let { locked(it) } == true) LOCKED else FAILED)
        }
    }

    private fun complete(
        turn: Int,
        s: Signature,
        data: ByteArray,
    ) {
        s.update(data)
        finish(turn, READY, Base64.encodeToString(s.sign(), Base64.NO_WRAP))
    }

    private fun finish(
        turn: Int,
        state: Int,
        text: String = "",
    ) {
        synchronized(lock) {
            if (signing != turn || signState != WAITING) return
            signState = state
            signature = text
        }
        Host.nativeDevice(SIGNED)
    }

    @android.annotation.TargetApi(29)
    private fun ask(
        a: Activity,
        turn: Int,
        s: Signature,
        data: ByteArray,
        reason: String,
    ) {
        a.runOnUiThread {
            attempt(turn) {
                val b = BiometricPrompt.Builder(a).setTitle(reason.ifEmpty { "Confirm it is you" })
                if (Build.VERSION.SDK_INT >= 30) {
                    b.setAllowedAuthenticators(
                        BiometricManager.Authenticators.BIOMETRIC_STRONG or BiometricManager.Authenticators.DEVICE_CREDENTIAL,
                    )
                } else {
                    b.setNegativeButton(a.getString(android.R.string.cancel), a.mainExecutor) { _, _ -> finish(turn, CANCELLED) }
                }
                val answer =
                    object : BiometricPrompt.AuthenticationCallback() {
                        override fun onAuthenticationSucceeded(result: BiometricPrompt.AuthenticationResult) {
                            worker.execute { attempt(turn) { complete(turn, result.cryptoObject?.signature ?: s, data) } }
                        }

                        override fun onAuthenticationError(
                            errorCode: Int,
                            errString: CharSequence,
                        ) = finish(turn, refused(errorCode))
                    }
                b.build().authenticate(BiometricPrompt.CryptoObject(s), CancellationSignal(), a.mainExecutor, answer)
            }
        }
    }

    private fun refused(code: Int): Int =
        when (code) {
            BiometricPrompt.BIOMETRIC_ERROR_USER_CANCELED,
            BiometricPrompt.BIOMETRIC_ERROR_CANCELED,
            BiometricPrompt.BIOMETRIC_ERROR_TIMEOUT,
            -> CANCELLED
            BiometricPrompt.BIOMETRIC_ERROR_LOCKOUT,
            BiometricPrompt.BIOMETRIC_ERROR_LOCKOUT_PERMANENT,
            -> DENIED
            BiometricPrompt.BIOMETRIC_ERROR_HW_UNAVAILABLE,
            BiometricPrompt.BIOMETRIC_ERROR_HW_NOT_PRESENT,
            BiometricPrompt.BIOMETRIC_ERROR_NO_BIOMETRICS,
            BiometricPrompt.BIOMETRIC_ERROR_NO_DEVICE_CREDENTIAL,
            -> CANNOT_CONFIRM
            else -> FAILED
        }

    /* "level, confirm, public key"; empty when there is no such key, and level 0 when Android does not tell. */
    @JvmStatic
    fun info(name: String): String {
        val alias = PREFIX + name
        val ks = store()
        if (!ks.containsAlias(alias)) return ""
        val info =
            try {
                (ks.getKey(alias, null) as? PrivateKey)?.let { infoOf(it) }
            } catch (e: Exception) {
                null
            }
        val public =
            try {
                ks.getCertificate(alias)?.publicKey?.encoded
            } catch (e: Exception) {
                null
            }
        return listOf(
            (if (info != null) levelOf(info) else UNKNOWN).toString(),
            if (info?.isUserAuthenticationRequired == true) "1" else "0",
            if (public != null) Base64.encodeToString(public, Base64.NO_WRAP) else "",
        ).joinToString("\u001f")
    }

    @JvmStatic
    fun list(): String =
        store()
            .aliases()
            .toList()
            .filter { it.startsWith(PREFIX) }
            .joinToString("\u001e") { it.substring(PREFIX.length) }

    @JvmStatic
    fun delete(name: String): Boolean {
        val ks = store()
        ks.deleteEntry(PREFIX + name)
        return !ks.containsAlias(PREFIX + name)
    }
}
