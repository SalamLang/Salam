package ir.salamlang.host

import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothProfile
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import java.util.UUID

// GATT client for device.ble. Android runs one GATT operation per connection
// at a time, so every read, write, subscribe, MTU and RSSI request goes
// through the queue of its Link. Event kinds 140 to 149 (docs/design/DEVICE_APIS.md).
object Ble {
    @JvmStatic external fun nativeEvent(kind: Int)

    private const val EV_STATE = 140
    private const val EV_SERVICES = 141
    private const val EV_READ = 142
    private const val EV_WRITE = 143
    private const val EV_NOTIFY = 144
    private const val EV_MTU = 145
    private const val EV_RSSI = 146

    private const val READ = 0
    private const val WRITE = 1
    private const val SUBSCRIBE = 2
    private const val MTU = 3
    private const val RSSI = 4

    private const val NOT_STARTED = 0
    private const val STARTED = 1
    private const val DONE = 2

    private val cccd: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")

    private class Op(val kind: Int, val key: String, val run: (BluetoothGatt) -> Int)

    private class Link(val id: String) {
        var gatt: BluetoothGatt? = null
        var state = 0
        var services = ""
        var mtu = 23
        var rssi = 0
        var busy: Op? = null
        val queue = java.util.LinkedList<Op>()
    }

    private val lock = Any()
    private val links = HashMap<String, Link>()
    private val ops = HashMap<String, Int>()
    private val values = HashMap<String, String>()
    private val inbox = java.util.LinkedList<String>()
    private var posted = false
    private var watching = false

    private fun hex(data: ByteArray?): String {
        if (data == null) return ""
        val digits = "0123456789abcdef"
        val sb = StringBuilder(data.size * 2)
        for (b in data) {
            val v = b.toInt() and 0xff
            sb.append(digits[v shr 4]).append(digits[v and 15])
        }
        return sb.toString()
    }

    private fun bytes(hex: String): ByteArray? {
        if (hex.length % 2 != 0) return null
        val out = ByteArray(hex.length / 2)
        for (i in out.indices) {
            val hi = Character.digit(hex[i * 2], 16)
            val lo = Character.digit(hex[i * 2 + 1], 16)
            if (hi < 0 || lo < 0) return null
            out[i] = ((hi shl 4) or lo).toByte()
        }
        return out
    }

    private fun uuid(text: String): UUID? =
        try {
            UUID.fromString(text)
        } catch (e: IllegalArgumentException) {
            null
        }

    private fun key(id: String, c: BluetoothGattCharacteristic): String = id + "|" + c.service.uuid + "|" + c.uuid

    private fun status(code: Int): Int =
        when (code) {
            BluetoothGatt.GATT_SUCCESS -> 2
            BluetoothGatt.GATT_READ_NOT_PERMITTED,
            BluetoothGatt.GATT_WRITE_NOT_PERMITTED,
            BluetoothGatt.GATT_INSUFFICIENT_AUTHENTICATION,
            BluetoothGatt.GATT_INSUFFICIENT_ENCRYPTION -> 3
            else -> 4
        }

    @android.annotation.TargetApi(18)
    private fun adapter(a: Activity): BluetoothAdapter? =
        (a.getSystemService(android.content.Context.BLUETOOTH_SERVICE) as? android.bluetooth.BluetoothManager)?.adapter

    private fun allowed(a: Activity): Boolean =
        Build.VERSION.SDK_INT < 31 ||
            a.checkSelfPermission("android.permission.BLUETOOTH_CONNECT") == android.content.pm.PackageManager.PERMISSION_GRANTED

    private fun find(g: BluetoothGatt, svc: String, chr: String): BluetoothGattCharacteristic? {
        val s = uuid(svc) ?: return null
        val c = uuid(chr) ?: return null
        return g.getService(s)?.getCharacteristic(c)
    }

    private fun post(kind: Int) {
        try {
            nativeEvent(kind)
        } catch (e: UnsatisfiedLinkError) {
        }
    }

    // The state of a characteristic is the state of its last request, so an
    // earlier one that ends while another waits does not report it as done.
    private fun finish(link: Link, op: Op, code: Int) {
        if (op.kind != READ && op.kind != WRITE) return
        if (link.queue.any { it.kind == op.kind && it.key == op.key }) return
        ops[op.kind.toString() + "|" + op.key] = code
    }

    private fun pump(link: Link) {
        while (link.busy == null) {
            val op = link.queue.poll() ?: return
            val g = link.gatt
            val r =
                if (g == null || link.state != 2) {
                    NOT_STARTED
                } else {
                    try {
                        op.run(g)
                    } catch (e: SecurityException) {
                        NOT_STARTED
                    } catch (e: RuntimeException) {
                        NOT_STARTED
                    }
                }
            when (r) {
                STARTED -> link.busy = op
                DONE -> finish(link, op, 2)
                else -> {
                    finish(link, op, 4)
                    if (op.kind == READ) post(EV_READ)
                    if (op.kind == WRITE) post(EV_WRITE)
                }
            }
        }
    }

    private fun done(link: Link, kind: Int, code: Int) {
        val op = link.busy ?: return
        if (op.kind != kind) return
        link.busy = null
        finish(link, op, status(code))
        pump(link)
    }

    private fun enqueue(id: String, op: Op): Boolean {
        val link = links[id] ?: return false
        if (link.state != 2) return false
        if (op.kind == READ || op.kind == WRITE) ops[op.kind.toString() + "|" + op.key] = 1
        link.queue.add(op)
        pump(link)
        return true
    }

    private fun drop(link: Link) {
        val left = ArrayList<Op>()
        link.busy?.let { left.add(it) }
        left.addAll(link.queue)
        link.busy = null
        link.queue.clear()
        for (op in left) finish(link, op, 4)
    }

    private fun lose(link: Link) {
        val g = link.gatt
        link.state = if (link.state == 2) 0 else 3
        link.gatt = null
        drop(link)
        try {
            g?.close()
        } catch (e: SecurityException) {
        }
    }

    // Android does not report a disconnect when Bluetooth is switched off.
    private fun watchAdapter(a: Activity) {
        if (watching) return
        watching = true
        val receiver =
            object : BroadcastReceiver() {
                override fun onReceive(c: Context?, i: Intent?) {
                    val s = i?.getIntExtra(BluetoothAdapter.EXTRA_STATE, BluetoothAdapter.ERROR)
                    if (s != BluetoothAdapter.STATE_TURNING_OFF && s != BluetoothAdapter.STATE_OFF) return
                    synchronized(lock) {
                        val open = links.values.filter { it.gatt != null }
                        if (open.isEmpty()) return
                        for (link in open) lose(link)
                    }
                    post(EV_STATE)
                }
            }
        a.applicationContext.registerReceiver(receiver, IntentFilter(BluetoothAdapter.ACTION_STATE_CHANGED))
    }

    private fun known(id: String, svc: String, chr: String): Boolean {
        val g = links[id]?.gatt ?: return false
        return find(g, svc, chr) != null
    }

    private fun linkOf(g: BluetoothGatt): Link? = links.values.firstOrNull { it.gatt === g }

    private fun listing(g: BluetoothGatt): String {
        val records = ArrayList<String>()
        for (s in g.services) {
            if (s.characteristics.isEmpty()) {
                records.add(s.uuid.toString() + "\u001f\u001f0")
            }
            for (c in s.characteristics) {
                records.add(s.uuid.toString() + "\u001f" + c.uuid + "\u001f" + c.properties)
            }
        }
        return records.joinToString("\u001e")
    }

    private fun received(g: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray?, code: Int) {
        synchronized(lock) {
            val link = linkOf(g) ?: return
            if (code == BluetoothGatt.GATT_SUCCESS) values[key(link.id, c)] = hex(value)
            done(link, READ, code)
        }
        post(EV_READ)
    }

    private fun changed(g: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray?) {
        var wake = false
        synchronized(lock) {
            val link = linkOf(g) ?: return
            val data = hex(value)
            values[key(link.id, c)] = data
            if (inbox.size >= 256) inbox.poll()
            inbox.add(link.id + "\u001f" + c.service.uuid + "\u001f" + c.uuid + "\u001f" + data)
            if (!posted) {
                posted = true
                wake = true
            }
        }
        if (wake) post(EV_NOTIFY)
    }

    private val callback =
        object : BluetoothGattCallback() {
            override fun onConnectionStateChange(gatt: BluetoothGatt, code: Int, newState: Int) {
                synchronized(lock) {
                    val link = linkOf(gatt) ?: return
                    if (newState == BluetoothProfile.STATE_CONNECTED && code == BluetoothGatt.GATT_SUCCESS) {
                        val started =
                            try {
                                gatt.discoverServices()
                            } catch (e: SecurityException) {
                                false
                            }
                        if (started) return
                    }
                    if (newState == BluetoothProfile.STATE_CONNECTED || newState == BluetoothProfile.STATE_DISCONNECTED) {
                        lose(link)
                    }
                }
                post(EV_STATE)
            }

            override fun onServicesDiscovered(gatt: BluetoothGatt, code: Int) {
                synchronized(lock) {
                    val link = linkOf(gatt) ?: return
                    if (code == BluetoothGatt.GATT_SUCCESS) {
                        link.services = listing(gatt)
                        link.state = 2
                    } else {
                        link.state = 3
                        link.gatt = null
                        try {
                            gatt.disconnect()
                            gatt.close()
                        } catch (e: SecurityException) {
                        }
                    }
                }
                post(EV_SERVICES)
            }

            @Deprecated("API 33 delivers the value as an argument")
            @Suppress("DEPRECATION")
            override fun onCharacteristicRead(gatt: BluetoothGatt, c: BluetoothGattCharacteristic, code: Int) {
                received(gatt, c, c.value, code)
            }

            override fun onCharacteristicRead(gatt: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray, code: Int) {
                received(gatt, c, value, code)
            }

            override fun onCharacteristicWrite(gatt: BluetoothGatt, c: BluetoothGattCharacteristic, code: Int) {
                synchronized(lock) {
                    val link = linkOf(gatt) ?: return
                    done(link, WRITE, code)
                }
                post(EV_WRITE)
            }

            @Deprecated("API 33 delivers the value as an argument")
            @Suppress("DEPRECATION")
            override fun onCharacteristicChanged(gatt: BluetoothGatt, c: BluetoothGattCharacteristic) {
                changed(gatt, c, c.value)
            }

            override fun onCharacteristicChanged(gatt: BluetoothGatt, c: BluetoothGattCharacteristic, value: ByteArray) {
                changed(gatt, c, value)
            }

            override fun onDescriptorWrite(gatt: BluetoothGatt, d: BluetoothGattDescriptor, code: Int) {
                synchronized(lock) {
                    val link = linkOf(gatt) ?: return
                    done(link, SUBSCRIBE, code)
                }
            }

            override fun onMtuChanged(gatt: BluetoothGatt, mtu: Int, code: Int) {
                synchronized(lock) {
                    val link = linkOf(gatt) ?: return
                    if (code == BluetoothGatt.GATT_SUCCESS) link.mtu = mtu
                    done(link, MTU, code)
                }
                post(EV_MTU)
            }

            override fun onReadRemoteRssi(gatt: BluetoothGatt, rssi: Int, code: Int) {
                synchronized(lock) {
                    val link = linkOf(gatt) ?: return
                    if (code == BluetoothGatt.GATT_SUCCESS) link.rssi = rssi
                    done(link, RSSI, code)
                }
                post(EV_RSSI)
            }
        }

    @JvmStatic
    fun supported(): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < 21) return false
        if (!a.packageManager.hasSystemFeature(android.content.pm.PackageManager.FEATURE_BLUETOOTH_LE)) return false
        return adapter(a) != null
    }

    @android.annotation.TargetApi(23)
    private fun openLe(a: Activity, dev: BluetoothDevice): BluetoothGatt? = dev.connectGatt(a, false, callback, BluetoothDevice.TRANSPORT_LE)

    @JvmStatic
    fun scan(filter: String, seconds: Int): Boolean = Host.btScanFor(filter, seconds)

    @JvmStatic
    fun connect(id: String): Boolean {
        val a = Host.activity ?: return false
        if (Build.VERSION.SDK_INT < 21 || !allowed(a)) return false
        val address = id.uppercase()
        if (!BluetoothAdapter.checkBluetoothAddress(address)) return false
        return try {
            val ad = adapter(a) ?: return false
            if (!ad.isEnabled) return false
            val dev = ad.getRemoteDevice(address)
            synchronized(lock) {
                val old = links[id]
                if (old != null && (old.state == 1 || old.state == 2)) return true
                old?.gatt?.close()
                watchAdapter(a)
                val link = Link(id)
                link.state = 1
                links[id] = link
                val g =
                    try {
                        if (Build.VERSION.SDK_INT >= 23) openLe(a, dev) else dev.connectGatt(a, false, callback)
                    } catch (e: RuntimeException) {
                        null
                    }
                if (g == null) {
                    link.state = 3
                    return false
                }
                link.gatt = g
            }
            post(EV_STATE)
            true
        } catch (e: SecurityException) {
            false
        } catch (e: IllegalArgumentException) {
            false
        }
    }

    @JvmStatic
    fun disconnect(id: String): Boolean {
        synchronized(lock) {
            val link = links[id] ?: return false
            val g = link.gatt
            val was = link.state
            link.state = 0
            link.gatt = null
            drop(link)
            try {
                g?.disconnect()
                g?.close()
            } catch (e: SecurityException) {
            }
            if (was != 1 && was != 2) return false
        }
        post(EV_STATE)
        return true
    }

    @JvmStatic
    fun state(id: String): Int = synchronized(lock) { links[id]?.state ?: 0 }

    @JvmStatic
    fun services(id: String): String {
        synchronized(lock) {
            val link = links[id] ?: return ""
            return if (link.state == 2) link.services else ""
        }
    }

    @JvmStatic
    fun read(id: String, svc: String, chr: String): Boolean =
        synchronized(lock) {
            known(id, svc, chr) && enqueue(id, Op(READ, "$id|$svc|$chr") { g ->
                val c = find(g, svc, chr)
                if (c != null && g.readCharacteristic(c)) STARTED else NOT_STARTED
            })
        }

    @android.annotation.TargetApi(33)
    private fun writeNew(g: BluetoothGatt, c: BluetoothGattCharacteristic, data: ByteArray, type: Int): Boolean =
        g.writeCharacteristic(c, data, type) == android.bluetooth.BluetoothStatusCodes.SUCCESS

    @Suppress("DEPRECATION")
    private fun writeOld(g: BluetoothGatt, c: BluetoothGattCharacteristic, data: ByteArray, type: Int): Boolean {
        c.writeType = type
        c.value = data
        return g.writeCharacteristic(c)
    }

    @JvmStatic
    fun write(id: String, svc: String, chr: String, hex: String, response: Boolean): Boolean {
        val data = bytes(hex) ?: return false
        val type =
            if (response) BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT else BluetoothGattCharacteristic.WRITE_TYPE_NO_RESPONSE
        return synchronized(lock) {
            known(id, svc, chr) && enqueue(id, Op(WRITE, "$id|$svc|$chr") { g ->
                val c = find(g, svc, chr)
                val ok = c != null && if (Build.VERSION.SDK_INT >= 33) writeNew(g, c, data, type) else writeOld(g, c, data, type)
                if (ok) STARTED else NOT_STARTED
            })
        }
    }

    @JvmStatic
    fun opState(id: String, svc: String, chr: String, kind: Int): Int =
        synchronized(lock) { ops[kind.toString() + "|" + id + "|" + svc + "|" + chr] ?: 0 }

    @JvmStatic
    fun value(id: String, svc: String, chr: String): String =
        synchronized(lock) { values["$id|$svc|$chr"] ?: "" }

    @android.annotation.TargetApi(33)
    private fun descriptorNew(g: BluetoothGatt, d: BluetoothGattDescriptor, value: ByteArray): Boolean =
        g.writeDescriptor(d, value) == android.bluetooth.BluetoothStatusCodes.SUCCESS

    @Suppress("DEPRECATION")
    private fun descriptorOld(g: BluetoothGatt, d: BluetoothGattDescriptor, value: ByteArray): Boolean {
        d.value = value
        return g.writeDescriptor(d)
    }

    private fun notifications(g: BluetoothGatt, svc: String, chr: String, enable: Boolean): Int {
        val c = find(g, svc, chr) ?: return NOT_STARTED
        if (!g.setCharacteristicNotification(c, enable)) return NOT_STARTED
        val d = c.getDescriptor(cccd) ?: return DONE
        val value =
            when {
                !enable -> BluetoothGattDescriptor.DISABLE_NOTIFICATION_VALUE
                (c.properties and BluetoothGattCharacteristic.PROPERTY_NOTIFY) == 0 &&
                    (c.properties and BluetoothGattCharacteristic.PROPERTY_INDICATE) != 0 ->
                    BluetoothGattDescriptor.ENABLE_INDICATION_VALUE
                else -> BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
            }
        val ok = if (Build.VERSION.SDK_INT >= 33) descriptorNew(g, d, value) else descriptorOld(g, d, value)
        return if (ok) STARTED else NOT_STARTED
    }

    @JvmStatic
    fun subscribe(id: String, svc: String, chr: String, enable: Boolean): Boolean =
        synchronized(lock) {
            known(id, svc, chr) && enqueue(id, Op(SUBSCRIBE, "$id|$svc|$chr") { g -> notifications(g, svc, chr, enable) })
        }

    @JvmStatic
    fun take(): String =
        synchronized(lock) {
            posted = false
            val all = inbox.joinToString("\u001e")
            inbox.clear()
            all
        }

    @android.annotation.TargetApi(21)
    private fun mtuRequest(g: BluetoothGatt, size: Int): Boolean = g.requestMtu(size)

    @JvmStatic
    fun requestMtu(id: String, size: Int): Boolean {
        if (Build.VERSION.SDK_INT < 21) return false
        return synchronized(lock) {
            enqueue(id, Op(MTU, "") { g -> if (mtuRequest(g, size)) STARTED else NOT_STARTED })
        }
    }

    @JvmStatic
    fun mtu(id: String): Int {
        synchronized(lock) {
            val link = links[id] ?: return 0
            return if (link.state == 2) link.mtu else 0
        }
    }

    @JvmStatic
    fun requestRssi(id: String): Boolean =
        synchronized(lock) {
            enqueue(id, Op(RSSI, "") { g -> if (g.readRemoteRssi()) STARTED else NOT_STARTED })
        }

    @JvmStatic
    fun rssi(id: String): Int = synchronized(lock) { links[id]?.rssi ?: 0 }
}
