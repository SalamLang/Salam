package ir.salamlang.host

import android.app.Activity
import android.os.Handler
import android.os.Looper
import ir.salamlang.plugin.SalamEvents
import java.io.ByteArrayOutputStream
import java.lang.reflect.AccessibleObject
import java.lang.reflect.InvocationHandler
import java.lang.reflect.InvocationTargetException
import java.lang.reflect.Member
import java.lang.reflect.Method
import java.lang.reflect.Modifier
import java.lang.reflect.Proxy
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

/**
 * Calls any Java class of the system for device.android. Plugins.kt runs the
 * methods here by name. A request and an answer are a row of values, each with
 * its kind in front: n, b0, i12;, r1.5;, t3:abc, o7; (an object kept here by
 * number) and l2: with its items. Lengths are counted in bytes of UTF-8.
 */
object JavaApi {
    private const val EVENT = "salam.java"
    private const val WAIT = 10L
    private val held = HashMap<Int, Any>()
    private val numbers = AtomicInteger()
    private val main by lazy { Handler(Looper.getMainLooper()) }

    private class Items(val list: List<Any?>)

    private class Reader(text: String) {
        private val data = text.toByteArray(Charsets.UTF_8)
        private var at = 0

        fun more() = at < data.size

        private fun until(end: Char): String {
            val from = at
            while (data[at].toInt() != end.code) at++
            return String(data, from, at++ - from, Charsets.UTF_8)
        }

        fun next(): Any? =
            when (val kind = data[at++].toInt().toChar()) {
                'n' -> null
                'b' -> data[at++].toInt() == '1'.code
                'i' -> until(';').toLong()
                'r' -> until(';').toDouble()
                't' -> {
                    val size = until(':').toInt()
                    at += size
                    String(data, at - size, size, Charsets.UTF_8)
                }
                'o' -> {
                    val id = until(';').toInt()
                    synchronized(held) { held[id] } ?: throw IllegalStateException("object $id was released")
                }
                'l' -> Items(List(until(':').toInt()) { next() })
                else -> throw IllegalArgumentException("unknown value kind $kind")
            }

        fun rest(): List<Any?> = ArrayList<Any?>().also { while (more()) it.add(next()) }
    }

    private fun write(out: ByteArrayOutputStream, value: Any?) {
        when (value) {
            null, Unit -> out.write('n'.code)
            is Boolean -> out.write((if (value) "b1" else "b0").toByteArray())
            is Byte, is Short, is Int, is Long -> out.write("i$value;".toByteArray())
            is Float, is Double -> out.write("r$value;".toByteArray())
            is Char, is String -> {
                val text = value.toString().replace('\u0000', '\uFFFD').toByteArray(Charsets.UTF_8)
                out.write("t${text.size}:".toByteArray())
                out.write(text)
            }
            else -> out.write(keep(value).toByteArray())
        }
    }

    private fun keep(value: Any): String {
        val id = numbers.incrementAndGet()
        synchronized(held) { held[id] = value }
        return "o$id;"
    }

    private fun text(values: List<Any?>): String {
        val out = ByteArrayOutputStream()
        for (v in values) write(out, v)
        return out.toString("UTF-8")
    }

    private fun run(onMain: Boolean, work: () -> Any?): Any? {
        if (!onMain || Looper.myLooper() == Looper.getMainLooper()) return work()
        val done = CountDownLatch(1)
        var reply: Any? = null
        var wrong: Throwable? = null
        main.post {
            try {
                reply = work()
            } catch (e: Throwable) {
                wrong = e
            }
            done.countDown()
        }
        if (!done.await(WAIT, TimeUnit.SECONDS)) throw IllegalStateException("the main thread did not answer")
        wrong?.let { throw it }
        return reply
    }

    /** A class by its Java name; an inner class may be written with a dot. */
    private fun find(name: String): Class<*> {
        var wanted = name
        while (true) {
            try {
                return Class.forName(wanted)
            } catch (e: ClassNotFoundException) {
                val dot = wanted.lastIndexOf('.')
                if (dot < 0) throw ClassNotFoundException(name)
                wanted = wanted.substring(0, dot) + "$" + wanted.substring(dot + 1)
            }
        }
    }

    private fun boxed(type: Class<*>): Class<*> =
        when (type) {
            java.lang.Boolean.TYPE -> java.lang.Boolean::class.java
            java.lang.Byte.TYPE -> java.lang.Byte::class.java
            java.lang.Short.TYPE -> java.lang.Short::class.java
            java.lang.Integer.TYPE -> java.lang.Integer::class.java
            java.lang.Long.TYPE -> java.lang.Long::class.java
            java.lang.Float.TYPE -> java.lang.Float::class.java
            java.lang.Double.TYPE -> java.lang.Double::class.java
            java.lang.Character.TYPE -> java.lang.Character::class.java
            else -> type
        }

    private fun whole(type: Class<*>, n: Long): Int =
        when (type) {
            java.lang.Integer::class.java -> if (n in Int.MIN_VALUE..Int.MAX_VALUE) 0 else -1
            java.lang.Long::class.java -> 1
            java.lang.Short::class.java -> if (n in Short.MIN_VALUE..Short.MAX_VALUE) 2 else -1
            java.lang.Byte::class.java -> if (n in Byte.MIN_VALUE..Byte.MAX_VALUE) 3 else -1
            java.lang.Double::class.java -> 4
            java.lang.Float::class.java -> 5
            else -> if (type.isAssignableFrom(java.lang.Integer::class.java)) 6 else -1
        }

    /** How far a value is from a parameter, or -1 when it does not fit. */
    private fun cost(type: Class<*>, value: Any?): Int {
        val to = boxed(type)
        return when (value) {
            null -> if (type.isPrimitive) -1 else 0
            is Long -> whole(to, value)
            is Double ->
                when (to) {
                    java.lang.Double::class.java -> 0
                    java.lang.Float::class.java -> 1
                    else -> if (to.isAssignableFrom(java.lang.Double::class.java)) 6 else -1
                }
            is String ->
                when {
                    to == String::class.java -> 0
                    to == java.lang.Character::class.java -> if (value.length == 1) 2 else -1
                    to.isAssignableFrom(String::class.java) -> if (to == Any::class.java) 6 else 1
                    else -> -1
                }
            is Items ->
                when {
                    type.isArray -> {
                        val each = value.list.map { cost(type.componentType!!, it) }
                        if (each.any { it < 0 }) -1 else each.maxOrNull() ?: 0
                    }
                    to.isAssignableFrom(ArrayList::class.java) -> 7
                    else -> -1
                }
            else -> if (to.isInstance(value)) (if (to == value.javaClass) 0 else if (to == Any::class.java) 6 else 1) else -1
        }
    }

    private fun fit(type: Class<*>, value: Any?): Any? {
        val to = boxed(type)
        return when (value) {
            is Long ->
                when (to) {
                    java.lang.Long::class.java -> value
                    java.lang.Short::class.java -> value.toShort()
                    java.lang.Byte::class.java -> value.toByte()
                    java.lang.Double::class.java -> value.toDouble()
                    java.lang.Float::class.java -> value.toFloat()
                    else -> if (value in Int.MIN_VALUE..Int.MAX_VALUE) value.toInt() else value
                }
            is Double -> if (to == java.lang.Float::class.java) value.toFloat() else value
            is String -> if (to == java.lang.Character::class.java) value[0] else value
            is Items ->
                if (type.isArray) {
                    val part = type.componentType!!
                    java.lang.reflect.Array.newInstance(part, value.list.size).also {
                        value.list.forEachIndexed { i, v -> java.lang.reflect.Array.set(it, i, fit(part, v)) }
                    }
                } else {
                    value.list.mapTo(ArrayList()) { fit(Any::class.java, it) }
                }
            else -> value
        }
    }

    private fun <T> best(all: List<T>, args: List<Any?>, types: (T) -> Array<Class<*>>): T? {
        var found: T? = null
        var least = Int.MAX_VALUE
        for (one in all) {
            val wanted = types(one)
            if (wanted.size != args.size) continue
            var sum = 0
            for (i in args.indices) {
                val c = cost(wanted[i], args[i])
                if (c < 0) {
                    sum = -1
                    break
                }
                sum += c
            }
            if (sum in 0 until least) {
                least = sum
                found = one
            }
        }
        return found
    }

    private fun told(args: List<Any?>) =
        args.joinToString(", ", "(", ")") {
            when (it) {
                null -> "null"
                is Items -> "a list of ${it.list.size}"
                is Long -> "a whole number"
                is Double -> "a real number"
                is String -> "a text"
                is Boolean -> "a boolean"
                else -> it.javaClass.name
            }
        }

    /** The public types of a class: an object of a hidden class is used through them. */
    private fun open(type: Class<*>, into: LinkedHashSet<Class<*>> = LinkedHashSet()): Set<Class<*>> {
        if (Modifier.isPublic(type.modifiers)) into.add(type)
        type.interfaces.forEach { open(it, into) }
        type.superclass?.let { open(it, into) }
        return into
    }

    private fun <T> reach(member: T): T where T : AccessibleObject, T : Member {
        if (!Modifier.isPublic(member.modifiers) || !Modifier.isPublic(member.declaringClass.modifiers)) {
            member.isAccessible = true
        }
        return member
    }

    private fun invoke(type: Class<*>, on: Any?, name: String, args: List<Any?>): Any? {
        val static = on == null
        val methods = open(type).flatMap { it.declaredMethods.asList() }.filter {
            it.name == name && Modifier.isPublic(it.modifiers) && Modifier.isStatic(it.modifiers) == static && !it.isBridge
        }
        val method = best<Method>(methods, args) { it.parameterTypes }
            ?: best<Method>(type.methods.filter { it.name == name && (!static || Modifier.isStatic(it.modifiers)) }, args) { it.parameterTypes }
            ?: throw NoSuchMethodException("${type.name}.$name${told(args)}")
        val types = method.parameterTypes
        return reach(method).invoke(on, *Array(args.size) { fit(types[it], args[it]) })
    }

    private fun build(type: Class<*>, args: List<Any?>): Any? {
        val maker = best(type.constructors.asList(), args) { it.parameterTypes }
            ?: throw NoSuchMethodException("new ${type.name}${told(args)}")
        val types = maker.parameterTypes
        return reach(maker).newInstance(*Array(args.size) { fit(types[it], args[it]) })
    }

    private fun handler(number: Long, answers: Any?) =
        InvocationHandler { proxy, method, given ->
            val args = given ?: emptyArray<Any?>()
            when {
                method.declaringClass == Any::class.java ->
                    when (method.name) {
                        "equals" -> proxy === args[0]
                        "hashCode" -> System.identityHashCode(proxy)
                        else -> "salam listener $number"
                    }
                else -> {
                    SalamEvents.post(EVENT, text(listOf<Any?>(number, method.name) + args))
                    val type = method.returnType
                    when {
                        type == Void.TYPE -> null
                        answers != null && cost(type, answers) >= 0 -> fit(type, answers)
                        type == java.lang.Boolean.TYPE -> false
                        type == java.lang.Character.TYPE -> '\u0000'
                        type.isPrimitive -> fit(type, 0L)
                        else -> null
                    }
                }
            }
        }

    private class Failed(private val text: String, cause: Throwable) : Exception(text, cause) {
        override fun toString() = text
    }

    private fun guarded(work: () -> String): String =
        try {
            work()
        } catch (e: Exception) {
            val cause = (e as? InvocationTargetException)?.cause ?: e
            throw Failed(cause.toString(), cause)
        }

    @JvmStatic
    fun activity(activity: Activity, arg: String): String = text(listOf(activity))

    @JvmStatic
    fun type(activity: Activity?, arg: String): String = guarded { text(listOf(find(Reader(arg).next() as String))) }

    /** main thread?, class, arguments */
    @JvmStatic
    fun make(activity: Activity?, arg: String): String = guarded {
        val given = Reader(arg)
        val onMain = given.next() as Boolean
        val type = find(given.next() as String)
        val args = given.rest()
        keep(run(onMain) { build(type, args) }!!)
    }

    /** main thread?, object or class name, method, arguments */
    @JvmStatic
    fun call(activity: Activity?, arg: String): String = guarded {
        val given = Reader(arg)
        val onMain = given.next() as Boolean
        val static = given.next() as Boolean
        val target = given.next() ?: throw NullPointerException("a call on null")
        val name = given.next() as String
        val args = given.rest()
        if (static) {
            val type = find(target as String)
            text(listOf(run(onMain) { invoke(type, null, name, args) }))
        } else {
            text(listOf(run(onMain) { invoke(target.javaClass, target, name, args) }))
        }
    }

    private fun field(given: Reader): Pair<java.lang.reflect.Field, Any?> {
        val static = given.next() as Boolean
        val target = given.next() ?: throw NullPointerException("a field of null")
        val type = if (static) find(target as String) else target.javaClass
        return reach(type.getField(given.next() as String)) to if (static) null else target
    }

    @JvmStatic
    fun get(activity: Activity?, arg: String): String = guarded {
        val (field, on) = field(Reader(arg))
        text(listOf(field.get(on)))
    }

    @JvmStatic
    fun set(activity: Activity?, arg: String): String = guarded {
        val given = Reader(arg)
        val (field, on) = field(given)
        val value = given.next()
        require(cost(field.type, value) >= 0) { "${field.name} does not take ${told(listOf(value))}" }
        field.set(on, fit(field.type, value))
        ""
    }

    @JvmStatic
    fun items(activity: Activity?, arg: String): String = guarded {
        when (val of = Reader(arg).next()) {
            null -> ""
            is Iterable<*> -> text(of.toList())
            is Map<*, *> -> text(of.entries.flatMap { listOf(it.key, it.value) })
            else -> {
                require(of.javaClass.isArray) { "${of.javaClass.name} is no array, list, set or map" }
                text(List(java.lang.reflect.Array.getLength(of)) { java.lang.reflect.Array.get(of, it) })
            }
        }
    }

    /** number, interface, answer */
    @JvmStatic
    fun listen(activity: Activity?, arg: String): String = guarded {
        val given = Reader(arg)
        val number = given.next() as Long
        val type = find(given.next() as String)
        require(type.isInterface) { "${type.name} is not an interface" }
        text(listOf(Proxy.newProxyInstance(type.classLoader ?: JavaApi::class.java.classLoader, arrayOf(type), handler(number, given.next()))))
    }

    @JvmStatic
    fun release(activity: Activity?, arg: String): String {
        val given = Reader(arg)
        synchronized(held) {
            while (given.more()) held.remove((given.next() as Long).toInt())
        }
        return ""
    }

    @JvmStatic
    fun count(activity: Activity?, arg: String): String = text(listOf(synchronized(held) { held.size }))
}
