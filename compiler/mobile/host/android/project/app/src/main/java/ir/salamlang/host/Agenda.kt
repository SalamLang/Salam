package ir.salamlang.host

import android.content.ContentResolver
import android.content.ContentUris
import android.content.ContentValues
import android.net.Uri
import android.provider.CalendarContract.Calendars
import android.provider.CalendarContract.Events
import android.provider.CalendarContract.Instances
import android.provider.CalendarContract.Reminders
import java.util.Calendar
import java.util.GregorianCalendar
import java.util.TimeZone

object Agenda {
    private const val FIELD = '\u001f'
    private const val RECORD = "\u001e"

    @JvmStatic
    fun run(op: Int, record: String): String {
        if (op == 4) return "+" + Host.permState("calendar")
        if (op == 5) return if (Host.permRequest("calendar")) "+" else "-the permission cannot be asked for"
        val resolver = Host.activity?.contentResolver ?: return "-the app has no activity"
        return try {
            "+" +
                when (op) {
                    0 -> sources(resolver)
                    1 -> events(resolver, record.split(FIELD))
                    2 -> save(resolver, record.split(FIELD))
                    else -> delete(resolver, record)
                }
        } catch (e: SecurityException) {
            "-no calendar permission; call RequestAccess first"
        } catch (e: Exception) {
            "-" + (e.message ?: e.toString())
        }
    }

    private fun plain(text: String?): String = (text ?: "").replace(FIELD, ' ').replace('\u001e', ' ')

    private fun instant(seconds: String, utc: String, zone: String, allDay: Boolean): Long {
        val wall = seconds.toLong() * 1000
        if (allDay || utc == "1") return wall
        val local = if (zone.isEmpty()) TimeZone.getDefault() else TimeZone.getTimeZone(zone)
        val parts = GregorianCalendar(TimeZone.getTimeZone("UTC")).apply { timeInMillis = wall }
        val there = GregorianCalendar(local)
        there.clear()
        there.set(
            parts.get(Calendar.YEAR),
            parts.get(Calendar.MONTH),
            parts.get(Calendar.DAY_OF_MONTH),
            parts.get(Calendar.HOUR_OF_DAY),
            parts.get(Calendar.MINUTE),
            parts.get(Calendar.SECOND),
        )
        return there.timeInMillis
    }

    private fun wall(millis: Long, zone: String, allDay: Boolean): Long {
        if (allDay || zone.isEmpty()) return millis / 1000
        return (millis + TimeZone.getTimeZone(zone).getOffset(millis)) / 1000
    }

    private fun sources(resolver: ContentResolver): String {
        val columns =
            arrayOf(
                Calendars._ID,
                Calendars.CALENDAR_DISPLAY_NAME,
                Calendars.ACCOUNT_NAME,
                Calendars.CALENDAR_ACCESS_LEVEL,
                Calendars.CALENDAR_COLOR,
            )
        val out = ArrayList<String>()
        resolver.query(Calendars.CONTENT_URI, columns, null, null, null)?.use { c ->
            while (c.moveToNext()) {
                val writable = if (c.getInt(3) >= Calendars.CAL_ACCESS_CONTRIBUTOR) "1" else "0"
                out.add(listOf(c.getString(0), plain(c.getString(1)), plain(c.getString(2)), writable, c.getInt(4)).joinToString(FIELD.toString()))
            }
        }
        return out.joinToString(RECORD)
    }

    private fun alarm(resolver: ContentResolver, event: Long): Int {
        resolver.query(Reminders.CONTENT_URI, arrayOf(Reminders.MINUTES), "${Reminders.EVENT_ID}=?", arrayOf(event.toString()), null)?.use { c ->
            if (c.moveToFirst()) return c.getInt(0)
        }
        return -1
    }

    private fun events(resolver: ContentResolver, part: List<String>): String {
        val begin = instant(part[0], part[1], part[2], false)
        val end = instant(part[3], part[4], part[5], false)
        val source = part[6]
        val limit = part[7].toInt()
        val address = Instances.CONTENT_URI.buildUpon()
        ContentUris.appendId(address, begin)
        ContentUris.appendId(address, end)
        val columns =
            arrayOf(
                Instances.EVENT_ID,
                Instances.TITLE,
                Instances.DESCRIPTION,
                Instances.EVENT_LOCATION,
                Instances.BEGIN,
                Instances.END,
                Instances.ALL_DAY,
                Instances.EVENT_TIMEZONE,
                Instances.RRULE,
                Instances.HAS_ALARM,
            )
        val where = if (source.isEmpty()) null else "${Instances.CALENDAR_ID}=?"
        val args = if (source.isEmpty()) null else arrayOf(source)
        val out = ArrayList<String>()
        resolver.query(address.build(), columns, where, args, "${Instances.BEGIN} ASC")?.use { c ->
            while (out.size < limit && c.moveToNext()) {
                val id = c.getLong(0)
                val allDay = c.getInt(6) != 0
                val zone = plain(c.getString(7))
                out.add(
                    listOf(
                        id,
                        plain(c.getString(1)),
                        plain(c.getString(2)),
                        plain(c.getString(3)),
                        wall(c.getLong(4), zone, allDay),
                        wall(c.getLong(5), zone, allDay),
                        if (allDay) "1" else "0",
                        if (allDay) "" else zone,
                        plain(c.getString(8)),
                        if (c.getInt(9) != 0) alarm(resolver, id) else -1,
                    ).joinToString(FIELD.toString()),
                )
            }
        }
        return out.joinToString(RECORD)
    }

    private fun writableCalendar(resolver: ContentResolver): Long {
        val columns = arrayOf(Calendars._ID)
        val where = "${Calendars.CALENDAR_ACCESS_LEVEL}>=${Calendars.CAL_ACCESS_CONTRIBUTOR}"
        resolver.query(Calendars.CONTENT_URI, columns, where, null, "${Calendars.IS_PRIMARY} DESC, ${Calendars._ID} ASC")?.use { c ->
            if (c.moveToFirst()) return c.getLong(0)
        }
        throw IllegalStateException("there is no calendar to write to; add an account on the phone")
    }

    private fun repeats(resolver: ContentResolver, address: Uri): Boolean {
        resolver.query(address, arrayOf(Events.RRULE, Events.RDATE), null, null, null)?.use { c ->
            if (c.moveToFirst()) return !c.getString(0).isNullOrEmpty() || !c.getString(1).isNullOrEmpty()
        }
        throw IllegalStateException("no event has this uid")
    }

    private fun unchanged(resolver: ContentResolver, address: Uri, column: String, seconds: String, zone: String): Long? {
        resolver.query(address, arrayOf(column, Events.EVENT_TIMEZONE), null, null, null)?.use { c ->
            if (c.moveToFirst() && !c.isNull(0) && c.getString(1) == zone) {
                val old = c.getLong(0)
                if (wall(old, zone, false) == seconds.toLong()) return old
            }
        }
        return null
    }

    private fun save(resolver: ContentResolver, part: List<String>): String {
        val uid = part[0]
        val source = part[1]
        val allDay = part[11] == "1"
        val rule = part[12]
        val minutes = part[13].toInt()
        var begin = instant(part[5], part[6], part[7], allDay)
        var end = instant(part[8], part[9], part[10], allDay)
        val zone =
            when {
                allDay || part[6] == "1" -> "UTC"
                part[7].isEmpty() -> TimeZone.getDefault().id
                else -> part[7]
            }
        val existing = if (uid.isEmpty()) null else uid.toLongOrNull() ?: throw IllegalStateException("no event has this uid")
        if (existing != null && !allDay) {
            val address = ContentUris.withAppendedId(Events.CONTENT_URI, existing)
            if (part[6] != "1") begin = unchanged(resolver, address, Events.DTSTART, part[5], zone) ?: begin
            if (part[9] != "1") end = unchanged(resolver, address, Events.DTEND, part[8], zone) ?: end
        }
        val values = ContentValues()
        values.put(Events.TITLE, part[2])
        values.put(Events.DESCRIPTION, part[3])
        values.put(Events.EVENT_LOCATION, part[4])
        values.put(Events.DTSTART, begin)
        values.put(Events.ALL_DAY, if (allDay) 1 else 0)
        values.put(Events.EVENT_TIMEZONE, zone)
        if (rule.isEmpty()) {
            values.put(Events.DTEND, end)
        } else {
            val length = (end - begin) / 1000
            values.put(Events.RRULE, rule)
            values.put(Events.DURATION, if (allDay) "P${length / 86400}D" else "PT${length}S")
        }
        val id: Long
        if (existing == null) {
            val calendar =
                if (source.isEmpty()) {
                    writableCalendar(resolver)
                } else {
                    source.toLongOrNull() ?: throw IllegalStateException("no calendar has this id")
                }
            values.put(Events.CALENDAR_ID, calendar)
            val made = resolver.insert(Events.CONTENT_URI, values) ?: throw IllegalStateException("the event was not added")
            id = ContentUris.parseId(made)
        } else {
            id = existing
            val address = ContentUris.withAppendedId(Events.CONTENT_URI, id)
            if (repeats(resolver, address)) throw IllegalStateException("a repeating event cannot be edited yet")
            if (resolver.update(address, values, null, null) == 0) throw IllegalStateException("the event was not changed")
        }
        if (minutes != alarm(resolver, id)) {
            resolver.delete(Reminders.CONTENT_URI, "${Reminders.EVENT_ID}=?", arrayOf(id.toString()))
            if (minutes >= 0) {
                val reminder = ContentValues()
                reminder.put(Reminders.EVENT_ID, id)
                reminder.put(Reminders.MINUTES, minutes)
                reminder.put(Reminders.METHOD, Reminders.METHOD_ALERT)
                resolver.insert(Reminders.CONTENT_URI, reminder)
            }
        }
        return id.toString()
    }

    private fun delete(resolver: ContentResolver, uid: String): String {
        val id = uid.toLongOrNull() ?: throw IllegalStateException("no event has this uid")
        val gone = resolver.delete(ContentUris.withAppendedId(Events.CONTENT_URI, id), null, null)
        if (gone == 0) throw IllegalStateException("no event has this uid")
        return ""
    }
}
