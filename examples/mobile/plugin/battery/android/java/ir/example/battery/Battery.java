package ir.example.battery;

import android.app.Activity;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.content.IntentFilter;
import android.os.BatteryManager;

import ir.salamlang.plugin.SalamEvents;

public final class Battery {
    private static BroadcastReceiver receiver;

    private Battery() {
    }

    private static String describe(Intent state) {
        if (state == null) {
            return "";
        }
        int level = state.getIntExtra(BatteryManager.EXTRA_LEVEL, -1);
        int scale = state.getIntExtra(BatteryManager.EXTRA_SCALE, 100);
        int tenths = state.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0);
        return (level < 0 || scale <= 0 ? -1 : level * 100 / scale) + " " + tenths;
    }

    public static String read(Activity activity, String arg) {
        IntentFilter filter = new IntentFilter(Intent.ACTION_BATTERY_CHANGED);
        return describe(activity.getApplicationContext().registerReceiver(null, filter));
    }

    public static synchronized String watch(Activity activity, String arg) {
        if (receiver == null) {
            receiver = new BroadcastReceiver() {
                @Override
                public void onReceive(Context context, Intent state) {
                    SalamEvents.post("battery", describe(state));
                }
            };
            activity.getApplicationContext()
                    .registerReceiver(receiver, new IntentFilter(Intent.ACTION_BATTERY_CHANGED));
        }
        return "";
    }
}
