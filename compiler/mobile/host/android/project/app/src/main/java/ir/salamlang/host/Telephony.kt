package ir.salamlang.host

import android.app.Activity
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.telephony.PhoneStateListener
import android.telephony.SmsManager
import android.telephony.SubscriptionInfo
import android.telephony.SubscriptionManager
import android.telephony.TelephonyCallback
import android.telephony.TelephonyManager

object Telephony {
    @JvmStatic external fun nativeChanged()

    private const val IDLE = 0
    private const val WAITING = 1
    private const val READY = 2
    private const val DENIED = 3
    private const val FAILED = 4
    private const val SENT = "ir.salamlang.host.SMS_SENT"

    private var sims = ""
    private var simsAsked = IDLE

    private var smsAsked = IDLE
    private var smsNumber = ""
    private var smsText = ""
    private var smsSim = -1
    private var smsLeft = 0
    private var smsSerial = 0
    private var smsReceiver: BroadcastReceiver? = null

    private var ussdAsked = IDLE
    private var ussdCode = ""
    private var ussdSim = -1
    private var reply = ""
    private var ussdSerial = 0

    private var wantCalls = false
    private var listening = false
    @Volatile
    private var call = 0
    private var listener: PhoneStateListener? = null
    private var callback: Any? = null

    private fun manager(a: Activity): TelephonyManager? =
        a.getSystemService(Context.TELEPHONY_SERVICE) as? TelephonyManager

    private fun managerFor(a: Activity, sim: Int): TelephonyManager? {
        val tm = manager(a) ?: return null
        return if (sim >= 0 && Build.VERSION.SDK_INT >= 24) tm.createForSubscriptionId(sim) else tm
    }

    @JvmStatic
    fun supported(): Int {
        val a = Host.activity ?: return 0
        return if (a.packageManager.hasSystemFeature(PackageManager.FEATURE_TELEPHONY)) 1 else 0
    }

    // 1 granted, 2 denied, 0 not asked or the question is still open.
    private fun permission(name: String): Int = Host.permState(name)

    @JvmStatic
    fun requestSims(): Int {
        if (supported() == 0 || Build.VERSION.SDK_INT < 22) {
            simsAsked = FAILED
            return 0
        }
        if (permission("phone") == 1) {
            readSims()
        } else {
            simsAsked = WAITING
            Host.permRequest("phone", 4280)
        }
        return 1
    }

    @JvmStatic
    fun simsState(): Int {
        if (simsAsked == WAITING) {
            when (permission("phone")) {
                1 -> readSims()
                2 -> simsAsked = DENIED
            }
        }
        return simsAsked
    }

    @JvmStatic
    fun sims(): String = sims

    private fun clean(s: CharSequence?): String = (s ?: "").toString().replace('\u001e', ' ').replace('\u001f', ' ')

    private fun network(type: Int): String = when (type) {
        TelephonyManager.NETWORK_TYPE_GPRS, TelephonyManager.NETWORK_TYPE_EDGE, TelephonyManager.NETWORK_TYPE_CDMA,
        TelephonyManager.NETWORK_TYPE_1xRTT, TelephonyManager.NETWORK_TYPE_GSM -> "2g"
        TelephonyManager.NETWORK_TYPE_UMTS, TelephonyManager.NETWORK_TYPE_EVDO_0, TelephonyManager.NETWORK_TYPE_EVDO_A,
        TelephonyManager.NETWORK_TYPE_EVDO_B, TelephonyManager.NETWORK_TYPE_HSDPA, TelephonyManager.NETWORK_TYPE_HSUPA,
        TelephonyManager.NETWORK_TYPE_HSPA, TelephonyManager.NETWORK_TYPE_HSPAP, TelephonyManager.NETWORK_TYPE_EHRPD,
        TelephonyManager.NETWORK_TYPE_TD_SCDMA -> "3g"
        TelephonyManager.NETWORK_TYPE_LTE -> "4g"
        TelephonyManager.NETWORK_TYPE_NR -> "5g"
        else -> ""
    }

    private fun readSims() {
        val a = Host.activity ?: return
        if (Build.VERSION.SDK_INT < 22) {
            simsAsked = FAILED
            return
        }
        try {
            val subs = a.getSystemService(Context.TELEPHONY_SUBSCRIPTION_SERVICE) as SubscriptionManager
            val list: List<SubscriptionInfo> = subs.activeSubscriptionInfoList ?: emptyList()
            sims = list.joinToString("\u001e") { s ->
                val tm = managerFor(a, s.subscriptionId)
                val type = if (Build.VERSION.SDK_INT >= 24 && tm != null) network(tm.dataNetworkType) else ""
                val roaming = if (Build.VERSION.SDK_INT >= 24 && tm?.isNetworkRoaming == true) "1" else "0"
                listOf(
                    s.simSlotIndex.toString(), s.subscriptionId.toString(), clean(s.carrierName),
                    clean(s.countryIso), type, roaming
                ).joinToString("\u001f")
            }
            simsAsked = READY
        } catch (e: SecurityException) {
            simsAsked = DENIED
        }
    }

    @JvmStatic
    fun sendSms(number: String, text: String, sim: Int): Int {
        if (supported() == 0 || smsAsked == WAITING) return 0
        smsNumber = number
        smsText = text
        smsSim = sim
        smsAsked = WAITING
        smsLeft = 0
        if (permission("sms") == 1) {
            send()
        } else {
            Host.permRequest("sms", 4281)
        }
        return 1
    }

    @JvmStatic
    fun smsState(): Int {
        if (smsAsked == WAITING && smsLeft == 0) {
            when (permission("sms")) {
                1 -> send()
                2 -> smsAsked = DENIED
            }
        }
        return smsAsked
    }

    @Suppress("DEPRECATION")
    private fun smsManager(a: Activity, sim: Int): SmsManager? =
        if (Build.VERSION.SDK_INT >= 31) {
            val base = a.getSystemService(SmsManager::class.java)
            if (sim >= 0) base?.createForSubscriptionId(sim) else base
        } else if (sim >= 0 && Build.VERSION.SDK_INT >= 22) {
            SmsManager.getSmsManagerForSubscriptionId(sim)
        } else {
            SmsManager.getDefault()
        }

    private fun forget(a: Activity) {
        val old = smsReceiver ?: return
        smsReceiver = null
        try {
            a.unregisterReceiver(old)
        } catch (e: IllegalArgumentException) {
        }
    }

    @Suppress("UnspecifiedRegisterReceiverFlag")
    private fun send() {
        val a = Host.activity ?: return
        try {
            val manager = smsManager(a, smsSim) ?: run {
                smsAsked = FAILED
                return
            }
            val parts = manager.divideMessage(smsText)
            forget(a)
            smsSerial++
            val action = "$SENT.$smsSerial"
            smsLeft = parts.size
            val receiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context, intent: Intent) {
                    if (intent.action != action) return
                    if (resultCode != Activity.RESULT_OK) {
                        smsAsked = FAILED
                    } else if (--smsLeft <= 0 && smsAsked == WAITING) {
                        smsAsked = READY
                    }
                    nativeChanged()
                }
            }
            smsReceiver = receiver
            if (Build.VERSION.SDK_INT >= 33) {
                a.registerReceiver(receiver, IntentFilter(action), Context.RECEIVER_NOT_EXPORTED)
            } else {
                a.registerReceiver(receiver, IntentFilter(action))
            }
            val flags = if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
            val sent = ArrayList<PendingIntent>()
            for (i in 0 until parts.size) {
                val intent = Intent(action).setPackage(a.packageName)
                sent.add(PendingIntent.getBroadcast(a, smsSerial * 256 + i, intent, flags))
            }
            manager.sendMultipartTextMessage(smsNumber, null, parts, sent, null)
        } catch (e: Exception) {
            smsAsked = FAILED
        }
    }

    @JvmStatic
    fun ussd(code: String, sim: Int): Int {
        if (supported() == 0 || Build.VERSION.SDK_INT < 26 || ussdAsked == WAITING) return 0
        ussdCode = code
        ussdSim = sim
        reply = ""
        ussdAsked = WAITING
        ussdSerial = 0
        if (permission("ussd") == 1) {
            sendUssd()
        } else {
            Host.permRequest("ussd", 4282)
        }
        return 1
    }

    @JvmStatic
    fun ussdState(): Int {
        if (ussdAsked == WAITING && ussdSerial == 0) {
            when (permission("ussd")) {
                1 -> sendUssd()
                2 -> ussdAsked = DENIED
            }
        }
        return ussdAsked
    }

    @JvmStatic
    fun ussdReply(): String = reply

    private fun sendUssd() {
        val a = Host.activity ?: return
        if (Build.VERSION.SDK_INT < 26) return
        val tm = managerFor(a, ussdSim)
        if (tm == null) {
            ussdAsked = FAILED
            return
        }
        ussdSerial = 1
        try {
            tm.sendUssdRequest(ussdCode, object : TelephonyManager.UssdResponseCallback() {
                override fun onReceiveUssdResponse(t: TelephonyManager, request: String, response: CharSequence) {
                    reply = clean(response)
                    ussdAsked = READY
                    nativeChanged()
                }

                override fun onReceiveUssdResponseFailed(t: TelephonyManager, request: String, failureCode: Int) {
                    ussdAsked = FAILED
                    nativeChanged()
                }
            }, Handler(Looper.getMainLooper()))
        } catch (e: SecurityException) {
            ussdAsked = DENIED
        } catch (e: Exception) {
            ussdAsked = FAILED
        }
    }

    @JvmStatic
    fun startCalls(): Int {
        if (supported() == 0) return 0
        wantCalls = true
        if (permission("phone") == 1) {
            listen()
        } else {
            Host.permRequest("phone", 4283)
        }
        return 1
    }

    @JvmStatic
    fun callsRunning(): Int = if (wantCalls) 1 else 0

    @JvmStatic
    fun callState(): Int = if (wantCalls) call else 0

    @JvmStatic
    fun poll(): Int {
        if (wantCalls && !listening && permission("phone") == 1) listen()
        simsState()
        smsState()
        ussdState()
        return 0
    }

    private fun changed(state: Int) {
        val now = when (state) {
            TelephonyManager.CALL_STATE_IDLE -> 1
            TelephonyManager.CALL_STATE_RINGING -> 2
            TelephonyManager.CALL_STATE_OFFHOOK -> 3
            else -> 0
        }
        if (now != call) {
            call = now
            nativeChanged()
        }
    }

    private class Calls : TelephonyCallback(), TelephonyCallback.CallStateListener {
        override fun onCallStateChanged(state: Int) = changed(state)
    }

    @Suppress("DEPRECATION")
    private fun listen() {
        val a = Host.activity ?: return
        if (listening) return
        listening = true
        a.runOnUiThread {
            val tm = manager(a)
            if (tm == null || !wantCalls) return@runOnUiThread
            try {
                if (Build.VERSION.SDK_INT >= 31) {
                    val c = Calls()
                    tm.registerTelephonyCallback(a.applicationContext.mainExecutor, c)
                    callback = c
                } else {
                    val l = object : PhoneStateListener() {
                        @Deprecated("Deprecated in Java")
                        override fun onCallStateChanged(state: Int, phoneNumber: String?) = changed(state)
                    }
                    tm.listen(l, PhoneStateListener.LISTEN_CALL_STATE)
                    listener = l
                }
            } catch (e: SecurityException) {
                listening = false
            }
        }
    }

    @Suppress("DEPRECATION")
    @JvmStatic
    fun stopCalls(): Int {
        wantCalls = false
        call = 0
        val a = Host.activity ?: return 0
        a.runOnUiThread {
            val tm = manager(a)
            val c = callback
            if (tm != null && Build.VERSION.SDK_INT >= 31 && c is TelephonyCallback) tm.unregisterTelephonyCallback(c)
            listener?.let { tm?.listen(it, PhoneStateListener.LISTEN_NONE) }
            callback = null
            listener = null
            listening = false
        }
        return 0
    }
}
