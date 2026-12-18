package ir.salamlang.host

import android.app.Activity
import android.content.pm.PackageManager
import android.media.midi.MidiDevice
import android.media.midi.MidiDeviceInfo
import android.media.midi.MidiInputPort
import android.media.midi.MidiManager
import android.media.midi.MidiOutputPort
import android.media.midi.MidiReceiver
import android.os.Build
import android.os.Handler
import android.os.Looper

object Midi {
    @JvmStatic external fun nativePorts(session: Int, records: String)

    @JvmStatic external fun nativeData(session: Int, id: String, bytes: ByteArray, offset: Int, count: Int, time: Double)

    @JvmStatic external fun nativeClosed(session: Int, id: String)

    private val main = Handler(Looper.getMainLooper())

    @Volatile
    private var session = 0
    private var impl: Any? = null

    @JvmStatic
    fun supported(): Boolean {
        val a = Host.activity ?: return false
        return Build.VERSION.SDK_INT >= 23 && a.packageManager.hasSystemFeature(PackageManager.FEATURE_MIDI)
    }

    @JvmStatic
    @Synchronized
    fun start(mine: Int): Boolean {
        if (!supported() || Build.VERSION.SDK_INT < 23) return false
        val a = Host.activity ?: return false
        val manager = a.getSystemService(android.content.Context.MIDI_SERVICE) as? MidiManager ?: return false
        session = mine
        val now = MidiLink(manager, mine, main)
        impl = now
        main.post { now.begin() }
        return true
    }

    @JvmStatic
    @Synchronized
    fun stop(): Boolean {
        session = 0
        val old = impl
        impl = null
        if (Build.VERSION.SDK_INT >= 23 && old is MidiLink) main.post { old.end() }
        return true
    }

    fun isCurrent(mine: Int): Boolean = mine != 0 && mine == session

    @JvmStatic
    @Synchronized
    fun open(id: String): Boolean {
        val now = impl
        if (Build.VERSION.SDK_INT < 23 || now !is MidiLink) return false
        main.post { now.open(id) }
        return true
    }

    @JvmStatic
    @Synchronized
    fun close(id: String): Boolean {
        val now = impl
        if (Build.VERSION.SDK_INT < 23 || now !is MidiLink) return false
        main.post { now.close(id) }
        return true
    }

    @JvmStatic
    @Synchronized
    fun send(id: String, bytes: ByteArray): Boolean {
        val now = impl
        if (Build.VERSION.SDK_INT < 23 || now !is MidiLink) return false
        main.post { now.send(id, bytes) }
        return true
    }
}

@android.annotation.TargetApi(23)
class MidiLink(private val manager: MidiManager, private val mine: Int, private val main: Handler) :
    MidiManager.DeviceCallback() {
    private class Wire(val device: Int) {
        var input: MidiInputPort? = null
        var output: MidiOutputPort? = null
        val waiting = ArrayList<ByteArray>()
    }

    private val infos = LinkedHashMap<Int, MidiDeviceInfo>()
    private val devices = HashMap<Int, MidiDevice>()
    private val opening = HashSet<Int>()
    private val wires = LinkedHashMap<String, Wire>()
    private var ended = false

    @Suppress("DEPRECATION")
    fun begin() {
        if (ended) return
        manager.registerDeviceCallback(this, main)
        for (info in manager.devices) infos[info.id] = info
        tell()
    }

    fun end() {
        if (ended) return
        ended = true
        manager.unregisterDeviceCallback(this)
        for (id in wires.keys.toList()) close(id)
        for (d in devices.values) quietly { d.close() }
        devices.clear()
    }

    private inline fun quietly(work: () -> Unit) {
        try {
            work()
        } catch (e: java.io.IOException) {
            android.util.Log.w("salam", "midi: $e")
        }
    }

    private fun clean(s: String): String = s.filter { it >= ' ' }

    private fun title(info: MidiDeviceInfo, port: MidiDeviceInfo.PortInfo): String {
        val name = info.properties.getString(MidiDeviceInfo.PROPERTY_NAME) ?: "MIDI"
        return clean(if (port.name.isNullOrEmpty()) name else name + " " + port.name)
    }

    private fun tell() {
        val rows = ArrayList<String>()
        for (info in infos.values) {
            for (p in info.ports) {
                val incoming = p.type == MidiDeviceInfo.PortInfo.TYPE_OUTPUT
                val id = (if (incoming) "in:" else "out:") + info.id + ":" + p.portNumber
                rows.add(id + "\u001f" + title(info, p) + "\u001f" + (if (incoming) "1" else "0"))
            }
        }
        Midi.nativePorts(mine, rows.joinToString("\u001e"))
    }

    override fun onDeviceAdded(info: MidiDeviceInfo) {
        if (ended) return
        infos[info.id] = info
        tell()
    }

    override fun onDeviceRemoved(info: MidiDeviceInfo) {
        if (ended) return
        infos.remove(info.id)
        for ((id, wire) in wires.toList()) {
            if (wire.device == info.id) lose(id)
        }
        devices.remove(info.id)?.let { quietly { it.close() } }
        tell()
    }

    private fun lose(id: String) {
        close(id)
        Midi.nativeClosed(mine, id)
    }

    fun open(id: String) {
        val parts = id.split(":")
        val device = parts.getOrNull(1)?.toIntOrNull()
        val info = infos[device]
        if (ended || device == null || info == null) {
            Midi.nativeClosed(mine, id)
            return
        }
        if (wires.containsKey(id)) return
        wires[id] = Wire(device)
        val ready = devices[device]
        if (ready != null) {
            join(ready, id)
        } else if (opening.add(device)) {
            manager.openDevice(info, { opened -> arrived(device, opened) }, main)
        }
    }

    private fun arrived(device: Int, opened: MidiDevice?) {
        opening.remove(device)
        val wanted = wires.filterValues { it.device == device }.keys.toList()
        if (opened == null) {
            for (id in wanted) lose(id)
            return
        }
        if (ended || wanted.isEmpty()) {
            quietly { opened.close() }
            return
        }
        devices[device] = opened
        for (id in wanted) join(opened, id)
    }

    private fun join(device: MidiDevice, id: String) {
        val wire = wires[id] ?: return
        val port = id.split(":").getOrNull(2)?.toIntOrNull() ?: -1
        if (id.startsWith("in:")) {
            val output = device.openOutputPort(port)
            if (output == null) {
                lose(id)
                return
            }
            wire.output = output
            output.connect(object : MidiReceiver() {
                override fun onSend(msg: ByteArray, offset: Int, count: Int, timestamp: Long) {
                    if (!Midi.isCurrent(mine)) return
                    val at = if (timestamp > 0) timestamp else System.nanoTime()
                    Midi.nativeData(mine, id, msg, offset, count, at / 1e9)
                }
            })
            return
        }
        val input = device.openInputPort(port)
        if (input == null) {
            lose(id)
            return
        }
        wire.input = input
        for (bytes in wire.waiting) write(id, input, bytes)
        wire.waiting.clear()
    }

    private fun write(id: String, port: MidiInputPort, bytes: ByteArray) {
        try {
            var at = 0
            while (at < bytes.size) {
                val n = minOf(bytes.size - at, port.maxMessageSize)
                port.send(bytes, at, n)
                at += n
            }
        } catch (e: java.io.IOException) {
            android.util.Log.w("salam", "midi send: $e")
            lose(id)
        }
    }

    fun send(id: String, bytes: ByteArray) {
        val wire = wires[id] ?: return
        val port = wire.input
        if (port == null) wire.waiting.add(bytes) else write(id, port, bytes)
    }

    fun close(id: String) {
        val wire = wires.remove(id) ?: return
        wire.output?.let { quietly { it.close() } }
        wire.input?.let { quietly { it.close() } }
        if (wires.values.none { it.device == wire.device }) {
            devices.remove(wire.device)?.let { quietly { it.close() } }
        }
    }
}
