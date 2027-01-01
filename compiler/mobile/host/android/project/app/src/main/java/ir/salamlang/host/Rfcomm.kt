package ir.salamlang.host

import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothServerSocket
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import java.io.IOException
import java.util.UUID
import java.util.concurrent.LinkedBlockingQueue

// Classic Bluetooth serial links for device.rfcomm. Each link has a thread that
// reads and one that writes, and a link ends when either fails, which is how a
// phone that walked away is noticed. Event kinds 300 to 309
// (docs/design/DEVICE_APIS.md).
object Rfcomm {
    @JvmStatic external fun nativeEvent(kind: Int)

    private const val EV_LIST = 300
    private const val EV_LINK = 301
    private const val EV_DATA = 302

    private const val DISCOVERABLE = 4244
    private const val MAX_INBOX = 1 shl 20
    private const val MAX_QUEUE = 1 shl 18

    private class Link(val id: String) {
        var state = 0
        var socket: BluetoothSocket? = null
        var queued = 0
        val queue = LinkedBlockingQueue<ByteArray>()
    }

    private class Near(val name: String, val paired: Boolean)

    private val lock = Object()
    private val main = Handler(Looper.getMainLooper())
    private val links = LinkedHashMap<String, Link>()
    private val near = LinkedHashMap<String, Near>()
    private val inbox = java.util.LinkedList<String>()
    private var held = 0
    private var posted = false
    private var watching = false
    private var looking = false
    private var round = 0
    private var door: BluetoothServerSocket? = null
    private var listening = 0

    private fun hex(data: ByteArray, n: Int): String {
        val digits = "0123456789abcdef"
        val sb = StringBuilder(n * 2)
        for (i in 0 until n) {
            val v = data[i].toInt() and 0xff
            sb.append(digits[v shr 4]).append(digits[v and 15])
        }
        return sb.toString()
    }

    private fun post(kind: Int) {
        try {
            nativeEvent(kind)
        } catch (e: UnsatisfiedLinkError) {
        }
    }

    private fun clean(text: String?): String = (text ?: "").replace('\u001e', ' ').replace('\u001f', ' ').trim()

    private fun has(a: Activity, name: String): Boolean =
        Build.VERSION.SDK_INT < 31 || a.checkSelfPermission("android.permission.$name") == PackageManager.PERMISSION_GRANTED

    @android.annotation.TargetApi(18)
    private fun newAdapter(a: Activity): BluetoothAdapter? = (a.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager)?.adapter

    @Suppress("DEPRECATION")
    private fun adapter(a: Activity): BluetoothAdapter? =
        if (Build.VERSION.SDK_INT >= 18) newAdapter(a) else BluetoothAdapter.getDefaultAdapter()

    private fun ready(): BluetoothAdapter? {
        val a = Host.activity ?: return null
        if (!has(a, "BLUETOOTH_CONNECT")) return null
        val ad = adapter(a) ?: return null
        if (!ad.isEnabled) return null
        watch(a)
        return ad
    }

    private fun shut(s: java.io.Closeable?) {
        try {
            s?.close()
        } catch (e: IOException) {
        }
    }

    // Called with the lock held. True when the UI has to be woken.
    private fun tell(record: String): Boolean {
        inbox.add(record)
        if (posted) return false
        posted = true
        return true
    }

    /** Changes the state of a link; with a socket only while the link still uses it. */
    private fun move(link: Link, state: Int, of: BluetoothSocket? = null): Boolean {
        val wake: Boolean
        synchronized(lock) {
            if (link.state == state || links[link.id] !== link || (of != null && link.socket !== of)) return false
            link.state = state
            if (state != 1 && state != 2) {
                shut(link.socket)
                link.socket = null
                link.queue.clear()
                link.queued = 0
                link.queue.add(ByteArray(0))
                lock.notifyAll()
            }
            wake = tell("s\u001f" + link.id + "\u001f" + state)
        }
        if (wake) post(EV_LINK)
        return true
    }

    private fun reader(link: Link, s: BluetoothSocket) {
        val buf = ByteArray(8192)
        try {
            val input = s.inputStream
            while (true) {
                val n = input.read(buf)
                if (n < 0) break
                if (n == 0) continue
                var wake = false
                synchronized(lock) {
                    // Stop reading, and so the sender, until the app has taken what came.
                    while (held > MAX_INBOX && link.socket === s) lock.wait()
                    if (link.socket === s) {
                        held += n
                        wake = tell("m\u001f" + link.id + "\u001f" + hex(buf, n))
                    }
                }
                if (wake) post(EV_DATA)
            }
        } catch (e: IOException) {
        } catch (e: InterruptedException) {
        }
        end(link, s)
    }

    private fun writer(link: Link, s: BluetoothSocket) {
        try {
            val out = s.outputStream
            while (true) {
                val data = link.queue.take()
                if (data.isEmpty()) break
                out.write(data)
                synchronized(lock) { if (link.socket === s) link.queued -= data.size }
            }
        } catch (e: IOException) {
        } catch (e: InterruptedException) {
        }
        end(link, s)
    }

    private fun end(link: Link, s: BluetoothSocket) {
        if (!move(link, 0, s)) shut(s)
    }

    private fun run(link: Link, s: BluetoothSocket) {
        Thread({ writer(link, s) }, "salam-bt-write").start()
        Thread({ reader(link, s) }, "salam-bt-read").start()
    }

    private fun accepted(s: BluetoothSocket) {
        val id = s.remoteDevice.address
        val link: Link
        synchronized(lock) {
            val old = links[id]
            if (old != null && old.state == 2) {
                shut(s)
                return
            }
            // A call that arrives ends our own call to the same phone.
            shut(old?.socket)
            link = Link(id)
            link.socket = s
            links[id] = link
        }
        if (move(link, 2, s)) run(link, s) else shut(s)
    }

    private fun welcome(server: BluetoothServerSocket) {
        try {
            while (true) accepted(server.accept())
        } catch (e: IOException) {
        } catch (e: RuntimeException) {
        }
        shut(server)
        synchronized(lock) {
            if (door !== server) return
            door = null
            listening = 2
        }
        post(EV_LINK)
    }

    private fun watch(a: Activity) {
        synchronized(lock) {
            if (watching) return
            watching = true
        }
        val receiver =
            object : BroadcastReceiver() {
                override fun onReceive(c: Context?, i: Intent?) {
                    when (i?.action) {
                        BluetoothDevice.ACTION_FOUND -> found(i)
                        BluetoothAdapter.ACTION_DISCOVERY_FINISHED -> finished()
                        BluetoothAdapter.ACTION_SCAN_MODE_CHANGED -> post(EV_LIST)
                        BluetoothAdapter.ACTION_STATE_CHANGED -> {
                            val s = i.getIntExtra(BluetoothAdapter.EXTRA_STATE, BluetoothAdapter.ERROR)
                            if (s == BluetoothAdapter.STATE_TURNING_OFF || s == BluetoothAdapter.STATE_OFF) off()
                        }
                    }
                }
            }
        val filter = IntentFilter(BluetoothDevice.ACTION_FOUND)
        filter.addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
        filter.addAction(BluetoothAdapter.ACTION_SCAN_MODE_CHANGED)
        filter.addAction(BluetoothAdapter.ACTION_STATE_CHANGED)
        a.applicationContext.registerReceiver(receiver, filter)
    }

    private fun off() {
        val open = synchronized(lock) { links.values.filter { it.state == 1 || it.state == 2 } }
        for (link in open) move(link, if (link.state == 2) 0 else 3)
        val server = synchronized(lock) { door }
        shut(server)
        finished()
    }

    private fun finished() {
        synchronized(lock) {
            if (!looking) return
            looking = false
        }
        post(EV_LIST)
    }

    @Suppress("DEPRECATION")
    private fun found(i: Intent) {
        val dev: BluetoothDevice = i.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE) ?: return
        synchronized(lock) {
            if (near.size >= 200 && !near.containsKey(dev.address)) return
            val name =
                try {
                    clean(i.getStringExtra(BluetoothDevice.EXTRA_NAME) ?: dev.name)
                } catch (e: SecurityException) {
                    ""
                }
            near[dev.address] = Near(name.ifEmpty { near[dev.address]?.name ?: "" }, bonded(dev))
        }
        post(EV_LIST)
    }

    private fun bonded(dev: BluetoothDevice): Boolean =
        try {
            dev.bondState == BluetoothDevice.BOND_BONDED
        } catch (e: SecurityException) {
            false
        }

    private fun uuid(text: String): UUID? =
        try {
            UUID.fromString(text)
        } catch (e: IllegalArgumentException) {
            null
        }

    @JvmStatic
    fun supported(): Boolean {
        val a = Host.activity ?: return false
        return a.packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH) && adapter(a) != null
    }

    @JvmStatic
    fun paired(): String =
        try {
            val all = ready()?.bondedDevices ?: emptySet()
            all.joinToString("\u001e") { it.address + "\u001f" + clean(it.name) + "\u001f1" }
        } catch (e: SecurityException) {
            ""
        }

    @JvmStatic
    fun discover(seconds: Int): Boolean {
        val a = Host.activity ?: return false
        if (!has(a, "BLUETOOTH_SCAN")) return false
        val ad = ready() ?: return false
        val mine: Int
        synchronized(lock) {
            near.clear()
            mine = ++round
        }
        return try {
            ad.cancelDiscovery()
            if (!ad.startDiscovery()) return false
            synchronized(lock) { looking = true }
            main.postDelayed({ if (synchronized(lock) { mine == round && looking }) stopDiscover() }, seconds * 1000L)
            post(EV_LIST)
            true
        } catch (e: SecurityException) {
            false
        }
    }

    @JvmStatic
    fun stopDiscover(): Boolean {
        val a = Host.activity ?: return false
        return try {
            adapter(a)?.cancelDiscovery() ?: false
        } catch (e: SecurityException) {
            false
        } finally {
            finished()
        }
    }

    @JvmStatic
    fun discovering(): Boolean = synchronized(lock) { looking }

    @JvmStatic
    fun found(): String =
        synchronized(lock) {
            near.entries.joinToString("\u001e") { it.key + "\u001f" + it.value.name + "\u001f" + (if (it.value.paired) "1" else "0") }
        }

    @JvmStatic
    fun discoverable(seconds: Int): Boolean {
        val a = Host.activity ?: return false
        if (!has(a, "BLUETOOTH_ADVERTISE") || adapter(a) == null) return false
        watch(a)
        val intent = Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE)
        intent.putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, seconds)
        a.runOnUiThread {
            try {
                a.startActivityForResult(intent, DISCOVERABLE)
            } catch (e: RuntimeException) {
            }
        }
        return true
    }

    @JvmStatic
    fun isDiscoverable(): Boolean =
        try {
            ready()?.scanMode == BluetoothAdapter.SCAN_MODE_CONNECTABLE_DISCOVERABLE
        } catch (e: SecurityException) {
            false
        }

    @JvmStatic
    fun listen(name: String, service: String, secure: Boolean): Boolean {
        stopListen()
        val id = uuid(service) ?: return false
        val ad = ready()
        val server =
            try {
                if (secure) ad?.listenUsingRfcommWithServiceRecord(name, id) else ad?.listenUsingInsecureRfcommWithServiceRecord(name, id)
            } catch (e: IOException) {
                null
            } catch (e: SecurityException) {
                null
            }
        synchronized(lock) {
            door = server
            listening = if (server != null) 1 else 2
        }
        if (server != null) Thread({ welcome(server) }, "salam-bt-accept").start()
        return server != null
    }

    @JvmStatic
    fun stopListen(): Boolean {
        val server: BluetoothServerSocket?
        synchronized(lock) {
            server = door
            door = null
            listening = 0
        }
        shut(server)
        return server != null
    }

    @JvmStatic
    fun listening(): Int = synchronized(lock) { listening }

    private fun call(link: Link, s: BluetoothSocket) {
        val ok =
            try {
                s.connect()
                true
            } catch (e: IOException) {
                false
            } catch (e: RuntimeException) {
                false
            }
        if (!move(link, if (ok) 2 else 3, s)) {
            shut(s)
            return
        }
        if (ok) run(link, s)
    }

    @JvmStatic
    fun connect(id: String, service: String, secure: Boolean): Boolean {
        val address = id.uppercase()
        val svc = uuid(service) ?: return false
        if (!BluetoothAdapter.checkBluetoothAddress(address)) return false
        val ad = ready() ?: return false
        synchronized(lock) {
            val old = links[address]
            if (old != null && (old.state == 1 || old.state == 2)) return true
        }
        // A search slows a call down a lot.
        stopDiscover()
        return try {
            val dev = ad.getRemoteDevice(address)
            val s = if (secure) dev.createRfcommSocketToServiceRecord(svc) else dev.createInsecureRfcommSocketToServiceRecord(svc)
            val link = Link(address)
            val taken =
                synchronized(lock) {
                    // The other phone or a second call may have opened a link meanwhile.
                    val busy = links[address]?.socket != null
                    if (!busy) {
                        link.socket = s
                        links[address] = link
                    }
                    busy
                }
            if (taken) {
                shut(s)
                return true
            }
            move(link, 1)
            Thread({ call(link, s) }, "salam-bt-call").start()
            true
        } catch (e: IOException) {
            false
        } catch (e: SecurityException) {
            false
        }
    }

    @JvmStatic
    fun state(id: String): Int = synchronized(lock) { links[id.uppercase()]?.state ?: 0 }

    @JvmStatic
    fun peers(): String {
        val open = synchronized(lock) { links.values.filter { it.state == 2 }.map { it.id } }
        val ad = ready() ?: return ""
        return open.joinToString("\u001e") {
            val dev = ad.getRemoteDevice(it)
            val name =
                try {
                    clean(dev.name)
                } catch (e: SecurityException) {
                    ""
                }
            it + "\u001f" + name + "\u001f" + (if (bonded(dev)) "1" else "0")
        }
    }

    @JvmStatic
    fun send(id: String, hex: String): Boolean {
        val data =
            ByteArray(hex.length / 2) { i ->
                ((Character.digit(hex[i * 2], 16) shl 4) or Character.digit(hex[i * 2 + 1], 16)).toByte()
            }
        synchronized(lock) {
            val link = links[id.uppercase()] ?: return false
            if (link.state != 2 || data.isEmpty() || link.queued + data.size > MAX_QUEUE) return false
            link.queued += data.size
            link.queue.add(data)
        }
        return true
    }

    @JvmStatic
    fun close(id: String): Boolean {
        val link = synchronized(lock) { links[id.uppercase()] } ?: return false
        if (link.state != 1 && link.state != 2) return false
        move(link, 0)
        return true
    }

    @JvmStatic
    fun take(): String =
        synchronized(lock) {
            posted = false
            val all = inbox.joinToString("\u001e")
            inbox.clear()
            held = 0
            lock.notifyAll()
            all
        }
}
