package ir.salamlang.host

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.view.View
import android.widget.RemoteViews

open class SalamWidget(private val widget: String) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        manager.updateAppWidget(ids, Widgets.views(context, widget))
    }
}

object Widgets {
    private const val STORE = "salam_widgets"

    @JvmStatic
    fun update(name: String, record: String): Boolean {
        val context = Host.activity?.applicationContext ?: return false
        val provider =
            try {
                Class.forName("ir.salamlang.widget.Widget_$name")
            } catch (e: ClassNotFoundException) {
                return false
            }
        context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit().putString(name, record).apply()
        val manager = AppWidgetManager.getInstance(context) ?: return false
        val ids = manager.getAppWidgetIds(ComponentName(context, provider))
        if (ids.isNotEmpty()) manager.updateAppWidget(ids, views(context, name))
        return true
    }

    private fun id(context: Context, kind: String, name: String): Int =
        context.resources.getIdentifier(name, kind, context.packageName)

    private fun text(context: Context, name: String): String {
        val found = id(context, "string", name)
        return if (found == 0) "" else context.getString(found)
    }

    fun views(context: Context, name: String): RemoteViews {
        val views = RemoteViews(context.packageName, id(context, "layout", "salam_widget"))
        val record = context.getSharedPreferences(STORE, Context.MODE_PRIVATE).getString(name, null)
        val parts = record?.split('\u001f')
        val title = parts?.getOrNull(0) ?: text(context, "salam_widget_${name}_title")
        val percent = parts?.getOrNull(1)?.toIntOrNull() ?: -1
        val body = parts?.getOrNull(2)?.replace('\u001e', '\n') ?: text(context, "salam_widget_${name}_description")
        views.setTextViewText(id(context, "id", "salam_widget_title"), title)
        views.setTextViewText(id(context, "id", "salam_widget_body"), body)
        views.setViewVisibility(id(context, "id", "salam_widget_body"), if (body.isEmpty()) View.GONE else View.VISIBLE)
        val bar = id(context, "id", "salam_widget_progress")
        views.setViewVisibility(bar, if (percent < 0) View.GONE else View.VISIBLE)
        if (percent >= 0) views.setProgressBar(bar, 100, percent, false)
        val open =
            Intent(context, SalamActivity::class.java)
                .setData(Uri.parse("salam-widget://$name"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        views.setOnClickPendingIntent(
            id(context, "id", "salam_widget_root"),
            PendingIntent.getActivity(context, name.hashCode(), open, flags),
        )
        return views
    }
}
