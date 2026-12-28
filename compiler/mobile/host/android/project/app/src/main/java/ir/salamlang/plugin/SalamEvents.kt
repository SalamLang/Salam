package ir.salamlang.plugin

object SalamEvents {
    private const val LIMIT = 256
    private val queues = HashMap<String, ArrayDeque<String>>()

    @Volatile
    var wake: Runnable? = null

    @JvmStatic
    fun post(name: String, text: String) {
        synchronized(queues) {
            val queue = queues.getOrPut(name) { ArrayDeque() }
            if (queue.size >= LIMIT) queue.removeFirst()
            queue.addLast(text)
        }
        wake?.run()
    }

    @JvmStatic
    fun take(name: String): String? = synchronized(queues) { queues[name]?.removeFirstOrNull() }
}
