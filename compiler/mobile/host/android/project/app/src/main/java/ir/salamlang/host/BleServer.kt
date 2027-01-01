package ir.salamlang.host

import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothGattServer
import android.bluetooth.BluetoothGattServerCallback
import android.bluetooth.BluetoothGattService
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.AdvertiseCallback
import android.bluetooth.le.AdvertiseData
import android.bluetooth.le.AdvertiseSettings
import android.bluetooth.le.BluetoothLeAdvertiser
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.ParcelUuid
import java.util.UUID

// GATT server and advertising for device.bleserver: the phone is the device
// that others find and connect to. Android calls back for every Bluetooth LE
// connection of the phone, also the ones another app opened, so a client counts
// from its first read, write or subscription. Event kinds 290 to 299
// (docs/design/DEVICE_APIS.md).
@android.annotation.TargetApi(21)
object BleServer {
    @JvmStatic external fun nativeEvent(kind: Int)

    private const val EV_STATE = 290
    private const val EV_DATA = 291

    private const val MAX_INBOX = 4096
    private const val MAX_QUEUE = 256
    private const val MAX_TRIES = 6
    private val main by lazy { android.os.Handler(android.os.Looper.getMainLooper()) }
    private const val MAX_VALUE = 512

    private val cccd: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")

    private class Client(val device: BluetoothDevice) {
        var mtu = 23
        var known = false
        // What the client asked for: 1 notifications, 2 indications, which it confirms.
        val follows = HashMap<String, Int>()
        val parts = HashMap<String, java.io.ByteArrayOutputStream>()
    }

    private class Note(val device: BluetoothDevice, val key: String, val data: ByteArray) {
        var tries = 0
    }

    private val lock = Any()
    private var server: BluetoothGattServer? = null
    private var advertiser: BluetoothLeAdvertiser? = null
    private var advertising: AdvertiseCallback? = null
    private var state = 0
    private var round = 0
    private var watching = false
    private var posted = false
    // The client whose notification is on its way.
    private var sending: String? = null
    private val waiting = java.util.LinkedList<BluetoothGattService>()
    private val characteristics = LinkedHashMap<String, BluetoothGattCharacteristic>()
    private val values = HashMap<String, ByteArray>()
    private val clients = LinkedHashMap<String, Client>()
    private val notes = java.util.LinkedList<Note>()
    private val inbox = java.util.LinkedList<String>()

    private fun hex(data: ByteArray): String {
        val digits = "0123456789abcdef"
        val sb = StringBuilder(data.size * 2)
        for (b in data) {
            val v = b.toInt() and 0xff
            sb.append(digits[v shr 4]).append(digits[v and 15])
        }
        return sb.toString()
    }

    private fun bytes(hex: String): ByteArray =
        ByteArray(hex.length / 2) { i ->
            ((Character.digit(hex[i * 2], 16) shl 4) or Character.digit(hex[i * 2 + 1], 16)).toByte()
        }

    private fun key(c: BluetoothGattCharacteristic): String = c.service.uuid.toString() + "|" + c.uuid

    private fun post(kind: Int) {
        try {
            nativeEvent(kind)
        } catch (e: UnsatisfiedLinkError) {
        }
    }

    private fun manager(a: Activity): BluetoothManager? = a.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager

    private fun allowed(a: Activity): Boolean =
        Build.VERSION.SDK_INT < 31 ||
            (
                a.checkSelfPermission("android.permission.BLUETOOTH_CONNECT") == PackageManager.PERMISSION_GRANTED &&
                    a.checkSelfPermission("android.permission.BLUETOOTH_ADVERTISE") == PackageManager.PERMISSION_GRANTED
            )

    // Called with the lock held. True when the UI has to be woken.
    private fun tell(kind: String, id: String, c: String, data: String): Boolean {
        val at = c.indexOf('|')
        val svc = if (at < 0) "" else c.substring(0, at)
        inbox.add(kind + "\u001f" + id + "\u001f" + svc + "\u001f" + c.substring(at + 1) + "\u001f" + data)
        if (posted) return false
        posted = true
        return true
    }

    private fun client(device: BluetoothDevice): Client = clients.getOrPut(device.address) { Client(device) }

    private fun meet(device: BluetoothDevice): Boolean {
        val c = client(device)
        if (c.known) return false
        c.known = true
        return tell("c", device.address, "", "")
    }

    private fun leave(id: String): Boolean {
        val c = clients.remove(id) ?: return false
        val left = notes.filter { it.device.address != id }
        notes.clear()
        notes.addAll(left)
        return c.known && tell("d", id, "", "")
    }

    private fun answer(device: BluetoothDevice, request: Int, code: Int, offset: Int, value: ByteArray?) {
        try {
            server?.sendResponse(device, request, code, offset, value)
        } catch (e: SecurityException) {
        }
    }

    // Called with the lock held: closes everything and leaves the given state.
    private fun close(next: Int) {
        round++
        val cb = advertising
        try {
            if (cb != null) advertiser?.stopAdvertising(cb)
        } catch (e: RuntimeException) {
        }
        try {
            server?.close()
        } catch (e: RuntimeException) {
        }
        advertising = null
        advertiser = null
        server = null
        sending = null
        waiting.clear()
        characteristics.clear()
        for (id in clients.keys.toList()) leave(id)
        notes.clear()
        state = next
    }

    // Android does not report anything when Bluetooth is switched off.
    private fun watchAdapter(a: Activity) {
        if (watching) return
        watching = true
        val receiver =
            object : BroadcastReceiver() {
                override fun onReceive(c: Context?, i: Intent?) {
                    val s = i?.getIntExtra(BluetoothAdapter.EXTRA_STATE, BluetoothAdapter.ERROR)
                    if (s != BluetoothAdapter.STATE_TURNING_OFF && s != BluetoothAdapter.STATE_OFF) return
                    synchronized(lock) {
                        if (state != 1 && state != 2) return
                        close(4)
                    }
                    post(EV_STATE)
                }
            }
        a.applicationContext.registerReceiver(receiver, IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED))
    }

    private fun advertise(name: Boolean) {
        val ad = advertiser ?: return
        val service = characteristics.values.firstOrNull()?.service?.uuid ?: return
        val mine = round
        val cb =
            object : AdvertiseCallback() {
                override fun onStartSuccess(settings: AdvertiseSettings?) {
                    synchronized(lock) {
                        if (mine != round || state != 1) return
                        state = 2
                    }
                    post(EV_STATE)
                }

                override fun onStartFailure(code: Int) {
                    synchronized(lock) {
                        if (mine != round || state != 1) return
                        // The name of the phone did not fit next to the rest.
                        if (name && code == ADVERTISE_FAILED_DATA_TOO_LARGE) {
                            advertise(false)
                            return
                        }
                        close(4)
                    }
                    post(EV_STATE)
                }
            }
        val settings =
            AdvertiseSettings.Builder()
                .setAdvertiseMode(AdvertiseSettings.ADVERTISE_MODE_LOW_LATENCY)
                .setTxPowerLevel(AdvertiseSettings.ADVERTISE_TX_POWER_HIGH)
                .setConnectable(true)
                .setTimeout(0)
                .build()
        val data = AdvertiseData.Builder().addServiceUuid(ParcelUuid(service)).build()
        val more = AdvertiseData.Builder().setIncludeDeviceName(name).build()
        advertising = cb
        try {
            ad.startAdvertising(settings, data, more, cb)
        } catch (e: RuntimeException) {
            close(4)
            post(EV_STATE)
        }
    }

    // Android adds one service at a time.
    private fun next() {
        val s = waiting.poll()
        if (s == null) {
            advertise(true)
            return
        }
        val ok =
            try {
                server?.addService(s) ?: false
            } catch (e: RuntimeException) {
                false
            }
        if (!ok) {
            close(4)
            post(EV_STATE)
        }
    }

    @android.annotation.TargetApi(33)
    private fun sendNew(s: BluetoothGattServer, n: Note, c: BluetoothGattCharacteristic, confirm: Boolean): Boolean =
        s.notifyCharacteristicChanged(n.device, c, confirm, n.data) == android.bluetooth.BluetoothStatusCodes.SUCCESS

    @Suppress("DEPRECATION")
    private fun sendOld(s: BluetoothGattServer, n: Note, c: BluetoothGattCharacteristic, confirm: Boolean): Boolean {
        c.value = n.data
        return s.notifyCharacteristicChanged(n.device, c, confirm)
    }

    // Called with the lock held. One notification is on its way at a time.
    private fun pump() {
        while (sending == null) {
            val s = server ?: return
            val n = notes.poll() ?: return
            val c = characteristics[n.key] ?: continue
            val mode = clients[n.device.address]?.follows?.get(n.key) ?: continue
            val sent =
                try {
                    if (Build.VERSION.SDK_INT >= 33) sendNew(s, n, c, mode == 2) else sendOld(s, n, c, mode == 2)
                } catch (e: RuntimeException) {
                    false
                }
            if (sent) {
                sending = n.device.address
            } else if (++n.tries < MAX_TRIES) {
                // The radio is busy for a moment.
                notes.addFirst(n)
                main.postDelayed({ synchronized(lock) { pump() } }, 30L * n.tries)
                return
            }
        }
    }

    // Called with the lock held.
    private fun sent(id: String) {
        if (sending != id) return
        sending = null
        pump()
    }

    /** A stopped server may still call back; only the one of this round counts. */
    private fun callback(mine: Int) =
        object : BluetoothGattServerCallback() {
            override fun onServiceAdded(status: Int, service: BluetoothGattService?) {
                synchronized(lock) {
                    if (mine != round) return
                    if (state != 1) return
                    if (status == BluetoothGatt.GATT_SUCCESS) {
                        next()
                        return
                    }
                    close(4)
                }
                post(EV_STATE)
            }

            override fun onConnectionStateChange(device: BluetoothDevice, status: Int, now: Int) {
                val wake: Boolean
                synchronized(lock) {
                    if (mine != round) return
                    if (now != BluetoothProfile.STATE_DISCONNECTED) return
                    wake = leave(device.address)
                    sent(device.address)
                }
                if (wake) post(EV_DATA)
            }

            override fun onMtuChanged(device: BluetoothDevice, mtu: Int) {
                synchronized(lock) { if (mine == round) client(device).mtu = mtu }
            }

            override fun onCharacteristicReadRequest(
                device: BluetoothDevice,
                request: Int,
                offset: Int,
                c: BluetoothGattCharacteristic
            ) {
                val wake: Boolean
                synchronized(lock) {
                    if (mine != round) return
                    wake = meet(device)
                    val value = values[key(c)] ?: ByteArray(0)
                    if (offset > value.size) {
                        answer(device, request, BluetoothGatt.GATT_INVALID_OFFSET, offset, null)
                    } else {
                        answer(device, request, BluetoothGatt.GATT_SUCCESS, offset, value.copyOfRange(offset, value.size))
                    }
                }
                if (wake) post(EV_DATA)
            }

            override fun onCharacteristicWriteRequest(
                device: BluetoothDevice,
                request: Int,
                c: BluetoothGattCharacteristic,
                prepared: Boolean,
                reply: Boolean,
                offset: Int,
                value: ByteArray?
            ) {
                var wake: Boolean
                synchronized(lock) {
                    if (mine != round) return
                    wake = meet(device)
                    val data = value ?: ByteArray(0)
                    var code = BluetoothGatt.GATT_SUCCESS
                    if (prepared) {
                        val all = client(device).parts.getOrPut(key(c)) { java.io.ByteArrayOutputStream() }
                        if (offset != all.size()) {
                            code = BluetoothGatt.GATT_INVALID_OFFSET
                        } else if (offset + data.size > MAX_VALUE) {
                            code = BluetoothGatt.GATT_INVALID_ATTRIBUTE_LENGTH
                        } else {
                            all.write(data, 0, data.size)
                        }
                    } else if (inbox.size >= MAX_INBOX) {
                        code = BluetoothGatt.GATT_FAILURE
                    } else {
                        wake = tell("w", device.address, key(c), hex(data)) || wake
                    }
                    if (reply) answer(device, request, code, offset, data)
                }
                if (wake) post(EV_DATA)
            }

            override fun onExecuteWrite(device: BluetoothDevice, request: Int, execute: Boolean) {
                var wake = false
                synchronized(lock) {
                    if (mine != round) return
                    val parts = client(device).parts
                    var code = BluetoothGatt.GATT_SUCCESS
                    if (execute && parts.isNotEmpty() && inbox.size + parts.size > MAX_INBOX) {
                        code = BluetoothGatt.GATT_FAILURE
                    } else if (execute) {
                        for ((k, all) in parts) wake = tell("w", device.address, k, hex(all.toByteArray())) || wake
                    }
                    parts.clear()
                    answer(device, request, code, 0, null)
                }
                if (wake) post(EV_DATA)
            }

            override fun onDescriptorReadRequest(device: BluetoothDevice, request: Int, offset: Int, d: BluetoothGattDescriptor) {
                synchronized(lock) {
                    if (mine != round) return
                    val value =
                        when (client(device).follows[key(d.characteristic)]) {
                            1 -> BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                            2 -> BluetoothGattDescriptor.ENABLE_INDICATION_VALUE
                            else -> BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE
                        }
                    answer(device, request, BluetoothGatt.GATT_SUCCESS, offset, value)
                }
            }

            override fun onDescriptorWriteRequest(
                device: BluetoothDevice,
                request: Int,
                d: BluetoothGattDescriptor,
                prepared: Boolean,
                reply: Boolean,
                offset: Int,
                value: ByteArray?
            ) {
                var wake: Boolean
                synchronized(lock) {
                    if (mine != round) return
                    wake = meet(device)
                    if (d.uuid == cccd) {
                        val k = key(d.characteristic)
                        val mode = mode(d.characteristic, if (value == null || value.isEmpty()) 0 else value[0].toInt())
                        val follows = client(device).follows
                        val before = if (mode == 0) follows.remove(k) else follows.put(k, mode)
                        if ((before == null) != (mode == 0)) {
                            wake = tell(if (mode != 0) "s" else "u", device.address, k, "") || wake
                        }
                    }
                    if (reply) answer(device, request, BluetoothGatt.GATT_SUCCESS, offset, value)
                }
                if (wake) post(EV_DATA)
            }

            override fun onNotificationSent(device: BluetoothDevice, status: Int) {
                synchronized(lock) {
                    if (mine != round) return
                    sent(device.address)
                }
            }
        }

    /** The wish of a client, as far as the characteristic offers it. */
    private fun mode(c: BluetoothGattCharacteristic, bits: Int): Int =
        when {
            (bits and 1) != 0 && (c.properties and BluetoothGattCharacteristic.PROPERTY_NOTIFY) != 0 -> 1
            (bits and 2) != 0 && (c.properties and BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0 -> 2
            else -> 0
        }

    private fun parse(plan: String) {
        var last: BluetoothGattService? = null
        for (record in plan.split('\u001e')) {
            val f = record.split('\u001f')
            val id = UUID.fromString(f[0])
            var s = last
            if (s == null || s.uuid != id) {
                s = BluetoothGattService(id, BluetoothGattService.SERVICE_TYPE_PRIMARY)
                waiting.add(s)
                last = s
            }
            val bits = f[2].toInt()
            var rights = 0
            if ((bits and BluetoothGattCharacteristic.PROPERTY_READ) != 0) rights = BluetoothGattCharacteristic.PERMISSION_READ
            val write = BluetoothGattCharacteristic.PROPERTY_WRITE or BluetoothGattCharacteristic.PROPERTY_WRITE_NO_RESPONSE
            if ((bits and write) != 0) rights = rights or BluetoothGattCharacteristic.PERMISSION_WRITE
            val c = BluetoothGattCharacteristic(UUID.fromString(f[1]), bits, rights)
            val push = BluetoothGattCharacteristic.PROPERTY_NOTIFY or BluetoothGattCharacteristic.PROPERTY_INDICATE
            if ((bits and push) != 0) {
                val both = BluetoothGattDescriptor.PERMISSION_READ or BluetoothGattDescriptor.PERMISSION_WRITE
                c.addDescriptor(BluetoothGattDescriptor(cccd, both))
            }
            s.addCharacteristic(c)
            characteristics[key(c)] = c
        }
    }

    @JvmStatic
    fun supported(): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < 21) return false
        if (!a.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)) return false
        val ad = manager(a)?.adapter ?: return false
        // Tells nothing while Bluetooth is off, so only a radio that is on can say no.
        return try {
            !ad.isEnabled || ad.bluetoothLeAdvertiser != null
        } catch (e: SecurityException) {
            true
        }
    }

    // The name is for iOS and Linux: Android always shows the name of the phone.
    @JvmStatic
    fun start(plan: String, @Suppress("UNUSED_PARAMETER") name: String): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < 21) return false
        synchronized(lock) {
            if (state == 1 || state == 2) return false
            if (!allowed(a)) {
                state = 3
                return false
            }
            close(1)
            try {
                val m = manager(a)
                val ad = m?.adapter
                advertiser = if (ad != null && ad.isEnabled) ad.bluetoothLeAdvertiser else null
                if (m == null || advertiser == null) {
                    close(4)
                    return false
                }
                parse(plan)
                server = m.openGattServer(a.applicationContext, callback(round))
                if (server == null) {
                    close(4)
                    return false
                }
                watchAdapter(a)
                next()
            } catch (e: SecurityException) {
                close(3)
                return false
            } catch (e: RuntimeException) {
                close(4)
                return false
            }
            return state == 1
        }
    }

    @JvmStatic
    fun stop(): Boolean {
        val was: Int
        synchronized(lock) {
            was = state
            close(0)
            values.clear()
        }
        if (was != 0) post(EV_STATE)
        return was != 0
    }

    @JvmStatic
    fun state(): Int = synchronized(lock) { state }

    @JvmStatic
    fun setValue(svc: String, chr: String, hex: String): Boolean {
        synchronized(lock) { values["$svc|$chr"] = bytes(hex) }
        return true
    }

    @JvmStatic
    fun notify(id: String, svc: String, chr: String, hex: String): Boolean {
        val k = "$svc|$chr"
        synchronized(lock) {
            if (state != 2) return false
            val to = clients.values.filter { (id.isEmpty() || it.device.address == id) && it.follows.containsKey(k) }
            if (to.isEmpty() || notes.size + to.size > MAX_QUEUE) return false
            val data = bytes(hex)
            // A notification is cut to the packet size, so a longer one is refused.
            if (to.any { data.size > it.mtu - 3 }) return false
            for (c in to) notes.add(Note(c.device, k, data))
            pump()
            return true
        }
    }

    @JvmStatic
    fun clients(): String = synchronized(lock) { clients.values.filter { it.known }.joinToString("\u001e") { it.device.address } }

    @JvmStatic
    fun subscribers(svc: String, chr: String): String =
        synchronized(lock) { clients.values.filter { it.follows.containsKey("$svc|$chr") }.joinToString("\u001e") { it.device.address } }

    @JvmStatic
    fun mtu(id: String): Int = synchronized(lock) { clients[id]?.mtu ?: 0 }

    @JvmStatic
    fun disconnect(id: String): Boolean {
        synchronized(lock) {
            val c = clients[id] ?: return false
            val s = server ?: return false
            return try {
                // Android closes only a connection the server has joined itself.
                s.connect(c.device, false)
                s.cancelConnection(c.device)
                true
            } catch (e: RuntimeException) {
                false
            }
        }
    }

    @JvmStatic
    fun take(): String =
        synchronized(lock) {
            posted = false
            val all = inbox.joinToString("\u001e")
            inbox.clear()
            all
        }
}
