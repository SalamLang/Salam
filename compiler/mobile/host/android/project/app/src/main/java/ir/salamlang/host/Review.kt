package ir.salamlang.host

import android.app.Activity
import android.content.Context
import java.lang.reflect.Proxy

/* Play In-App Review, found at run time: only apps that depend on com.google.android.play:review have it. */
object Review {
    private const val FACTORY = "com.google.android.play.core.review.ReviewManagerFactory"
    private const val MANAGER = "com.google.android.play.core.review.ReviewManager"
    private const val INFO = "com.google.android.play.core.review.ReviewInfo"
    private const val TASK = "com.google.android.gms.tasks.Task"
    private const val LISTENER = "com.google.android.gms.tasks.OnCompleteListener"

    @JvmStatic
    fun available(): Boolean = try {
        Class.forName(FACTORY)
        true
    } catch (e: ClassNotFoundException) {
        false
    }

    @JvmStatic
    fun request(): Boolean {
        val a = Host.activity ?: return false
        if (!available()) return false
        a.runOnUiThread { start(a) }
        return true
    }

    private fun start(a: Activity) = quietly {
        val manager = Class.forName(FACTORY).getMethod("create", Context::class.java).invoke(null, a)
        val api = Class.forName(MANAGER)
        val asked = api.getMethod("requestReviewFlow").invoke(manager) ?: return@quietly
        whenDone(asked) { info ->
            val launch = api.getMethod("launchReviewFlow", Activity::class.java, Class.forName(INFO))
            if (!a.isFinishing) launch.invoke(manager, a, info)
        }
    }

    private fun whenDone(task: Any, then: (Any) -> Unit) {
        val listener = Class.forName(LISTENER)
        val proxy = Proxy.newProxyInstance(listener.classLoader, arrayOf(listener)) { self, method, args ->
            when (method.name) {
                "onComplete" -> {
                    quietly {
                        val done = args?.get(0)
                        val kind = Class.forName(TASK)
                        if (kind.getMethod("isSuccessful").invoke(done) == true) {
                            kind.getMethod("getResult").invoke(done)?.let(then)
                        }
                    }
                    null
                }
                "hashCode" -> System.identityHashCode(self)
                "equals" -> self === args?.get(0)
                "toString" -> "review"
                else -> null
            }
        }
        Class.forName(TASK).getMethod("addOnCompleteListener", listener).invoke(task, proxy)
    }

    private fun quietly(work: () -> Unit) {
        try {
            work()
        } catch (e: ReflectiveOperationException) {
            android.util.Log.w("salam", "in-app review: $e")
        } catch (e: RuntimeException) {
            android.util.Log.w("salam", "in-app review: $e")
        }
    }
}
