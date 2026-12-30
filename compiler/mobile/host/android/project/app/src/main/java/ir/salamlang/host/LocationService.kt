package ir.salamlang.host

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder

// Keeps location updates coming while the app is not on screen.
class LocationService : Service() {
    companion object {
        private const val NOTE = 0x5a1c
        private const val CHANNEL = "salam.location"

        var running: LocationService? = null
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        running = this
        // A foreground start has to be answered, even when it is no longer wanted.
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(NOTE, note(), ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
            } else {
                startForeground(NOTE, note())
            }
        } catch (e: Exception) {
            LocationWatch.serviceFailed()
            stopSelf()
            return START_NOT_STICKY
        }
        if (!LocationWatch.wantsService) stopSelf()
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        LocationWatch.leave()
        stopSelf()
    }

    override fun onDestroy() {
        if (running === this) running = null
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    private fun note(): Notification {
        val label = applicationInfo.loadLabel(packageManager).toString()
        val b =
            if (Build.VERSION.SDK_INT >= 26) {
                val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                nm.createNotificationChannel(NotificationChannel(CHANNEL, label, NotificationManager.IMPORTANCE_LOW))
                Notification.Builder(this, CHANNEL)
            } else {
                Notification.Builder(this)
            }
        val open = Intent(this, SalamActivity::class.java)
        open.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val fixed = PendingIntent.FLAG_UPDATE_CURRENT or if (Build.VERSION.SDK_INT >= 23) PendingIntent.FLAG_IMMUTABLE else 0
        return b.setSmallIcon(android.R.drawable.ic_menu_mylocation)
            .setContentTitle(label)
            .setContentText(LocationWatch.notice)
            .setContentIntent(PendingIntent.getActivity(this, NOTE, open, fixed))
            .setOngoing(true)
            .setShowWhen(false)
            .build()
    }
}
