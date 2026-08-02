package com.example.salat_time;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.os.SystemClock;
import android.text.format.DateUtils;
import android.widget.RemoteViews;

// This provider only displays the (name, epoch) most recently written by the Flutter/Dart
// side (see WidgetDataService.updateNextPrayerData). It performs no independent next-prayer
// computation and no network calls - Dart is the single source of truth for that logic.
public class NextPrayerWidgetProvider extends AppWidgetProvider {

    private static final String PREFS_NAME = "HomeWidgetPreferences"; // used by home_widget plugin
    private static final String KEY_NAME = "widget_next_prayer_name";
    private static final String KEY_EPOCH = "widget_next_prayer_epoch"; // string millis
    private static final String ACTION_TICK = "com.example.salat_time.ACTION_WIDGET_TICK";

    @Override
    public void onUpdate(Context context, AppWidgetManager appWidgetManager, int[] appWidgetIds) {
        for (int widgetId : appWidgetIds) {
            updateAppWidget(context, appWidgetManager, widgetId);
        }
        scheduleNextTick(context);
    }

    @Override
    public void onEnabled(Context context) {
        scheduleNextTick(context);
    }

    @Override
    public void onDisabled(Context context) {
        cancelTick(context);
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        super.onReceive(context, intent);
        String action = intent.getAction();
        if (ACTION_TICK.equals(action)
                || Intent.ACTION_TIME_TICK.equals(action)
                || Intent.ACTION_TIME_CHANGED.equals(action)
                || Intent.ACTION_TIMEZONE_CHANGED.equals(action)
                || Intent.ACTION_DATE_CHANGED.equals(action)
                || Intent.ACTION_BOOT_COMPLETED.equals(action)) {
            AppWidgetManager mgr = AppWidgetManager.getInstance(context);
            int[] ids = mgr.getAppWidgetIds(new android.content.ComponentName(context, NextPrayerWidgetProvider.class));
            for (int id : ids) {
                updateAppWidget(context, mgr, id);
            }
            scheduleNextTick(context);
        }
    }

    private static void scheduleNextTick(Context context) {
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        Intent i = new Intent(context, NextPrayerWidgetProvider.class).setAction(ACTION_TICK);
        PendingIntent pi = PendingIntent.getBroadcast(context, 0, i, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_CANCEL_CURRENT);
        long triggerAt = SystemClock.elapsedRealtime() + DateUtils.MINUTE_IN_MILLIS; // in 1 minute
        if (am != null) {
            am.setExactAndAllowWhileIdle(AlarmManager.ELAPSED_REALTIME_WAKEUP, triggerAt, pi);
        }
    }

    private static void cancelTick(Context context) {
        AlarmManager am = (AlarmManager) context.getSystemService(Context.ALARM_SERVICE);
        Intent i = new Intent(context, NextPrayerWidgetProvider.class).setAction(ACTION_TICK);
        PendingIntent pi = PendingIntent.getBroadcast(context, 0, i, PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_CANCEL_CURRENT);
        if (am != null) {
            am.cancel(pi);
        }
    }

    public static void updateAppWidget(Context context, AppWidgetManager appWidgetManager, int appWidgetId) {
        SharedPreferences prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE);
        String nextPrayer = prefs.getString(KEY_NAME, null);
        String epochStr = prefs.getString(KEY_EPOCH, null);

        if (nextPrayer == null) nextPrayer = "-";

        String countdown = "--:--:--";
        if (epochStr != null) {
            try {
                long target = Long.parseLong(epochStr);
                long now = System.currentTimeMillis();
                long diff = Math.max(0, target - now);
                long hours = diff / (1000 * 60 * 60);
                long minutes = (diff / (1000 * 60)) % 60;
                long seconds = (diff / 1000) % 60;
                countdown = String.format(java.util.Locale.US, "%02d:%02d:%02d", hours, minutes, seconds);
            } catch (Exception ignored) { }
        }

        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.widget_next_prayer);
        views.setTextViewText(R.id.tv_prayer_name, nextPrayer);
        views.setTextViewText(R.id.tv_countdown, countdown);

        Intent intent = context.getPackageManager().getLaunchIntentForPackage(context.getPackageName());
        if (intent != null) {
            PendingIntent pendingIntent = PendingIntent.getActivity(context, 0, intent, PendingIntent.FLAG_IMMUTABLE);
            views.setOnClickPendingIntent(R.id.tv_title, pendingIntent);
            views.setOnClickPendingIntent(R.id.tv_prayer_name, pendingIntent);
            views.setOnClickPendingIntent(R.id.tv_countdown, pendingIntent);
        }

        appWidgetManager.updateAppWidget(appWidgetId, views);
    }
}
