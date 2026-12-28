package ir.salamlang.host

import android.app.Activity
import android.util.Log
import ir.salamlang.plugin.SalamEvents
import java.lang.reflect.InvocationTargetException
import java.lang.reflect.Modifier

object Plugins {
    @JvmStatic
    fun take(name: String): String = SalamEvents.take(name)?.let { "+$it" } ?: ""

    @JvmStatic
    fun call(type: String, method: String, arg: String): String {
        val activity = Host.activity ?: return "-the app has no activity"
        return try {
            val target = Class.forName(type).getMethod(method, Activity::class.java, String::class.java)
            if (!Modifier.isStatic(target.modifiers)) {
                "-$type.$method is not static"
            } else {
                "+" + ((target.invoke(null, activity, arg) as String?) ?: "")
            }
        } catch (e: ClassNotFoundException) {
            "-no plugin class $type"
        } catch (e: NoSuchMethodException) {
            "-no method $method(Activity, String) in $type"
        } catch (e: InvocationTargetException) {
            Log.e("salam", "$type.$method failed", e.cause)
            "-" + (e.cause?.toString() ?: e.toString())
        } catch (e: Exception) {
            "-$e"
        }
    }
}
