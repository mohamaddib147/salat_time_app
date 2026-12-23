package io.github.mohamaddib147.salattime;

import android.app.AlarmManager;
import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.res.Configuration;
import android.os.Bundle;
import android.os.SystemClock;
import android.util.TypedValue;
import android.view.View;
import android.widget.RemoteViews;
import org.json.JSONObject;
import org.json.JSONException;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

public class NextPrayerWidgetProvider extends AppWidgetProvider {
    private static final String TICK = "io.github.mohamaddib147.salattime.ACTION_WIDGET_TICK";
    private static final String[] PRAYERS = {"Fajr", "Dhuhr", "Asr", "Maghrib", "Isha"};
    private static final int[] NAMES = {R.string.widget_fajr, R.string.widget_dhuhr,
        R.string.widget_asr, R.string.widget_maghrib, R.string.widget_isha};

    @Override
    public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
        for (int id : ids) render(context, manager, id);
        if (ids.length > 0) {
            AlarmManager alarms = context.getSystemService(AlarmManager.class);
            alarms.set(AlarmManager.ELAPSED_REALTIME,
                SystemClock.elapsedRealtime() + 60000 - System.currentTimeMillis() % 60000, tick(context));
        }
    }

    private PendingIntent tick(Context context) {
        return PendingIntent.getBroadcast(context, 0, new Intent(context, getClass()).setAction(TICK),
            PendingIntent.FLAG_IMMUTABLE | PendingIntent.FLAG_UPDATE_CURRENT);
    }

    @Override
    public void onDisabled(Context context) {
        context.getSystemService(AlarmManager.class).cancel(tick(context));
    }

    @Override
    public void onAppWidgetOptionsChanged(Context context, AppWidgetManager manager, int id, Bundle options) {
        render(context, manager, id);
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        super.onReceive(context, intent);
        String action = intent.getAction();
        if (TICK.equals(action) || Intent.ACTION_TIME_CHANGED.equals(action)
            || Intent.ACTION_TIMEZONE_CHANGED.equals(action) || Intent.ACTION_DATE_CHANGED.equals(action)
            || Intent.ACTION_BOOT_COMPLETED.equals(action) || Intent.ACTION_LOCALE_CHANGED.equals(action)) {
            AppWidgetManager manager = AppWidgetManager.getInstance(context);
            onUpdate(context, manager, manager.getAppWidgetIds(new ComponentName(context, getClass())));
        }
    }

    private void render(Context c, AppWidgetManager manager, int id) {
        Bundle size = manager.getAppWidgetOptions(id);
        boolean landscape = c.getResources().getConfiguration().orientation == Configuration.ORIENTATION_LANDSCAPE;
        int width = size.getInt(landscape ? AppWidgetManager.OPTION_APPWIDGET_MAX_WIDTH : AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH);
        int height = size.getInt(landscape ? AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT : AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT);
        boolean wide = width >= 240;
        boolean tall = wide && height >= 170 * c.getResources().getConfiguration().fontScale;
        boolean horizon = this instanceof SplitHorizonWidgetProvider;
        boolean arch = this instanceof ArchPillWidgetProvider;
        int layout = tall ? R.layout.widget_tall : (wide ? R.layout.widget_next_prayer : R.layout.widget_compact);
        RemoteViews card = new RemoteViews(c.getPackageName(), layout);
        c = themedContext(c);
        boolean dark = (c.getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK)
            == Configuration.UI_MODE_NIGHT_YES;
        SharedPreferences prefs = c.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE);
        JSONObject data;
        try {
            data = new JSONObject(prefs.getString("widget_schedule", "{}"));
        } catch (JSONException malformed) {
            data = new JSONObject();
        }
        JSONObject times = data.optJSONObject("times");
        long now = System.currentTimeMillis();
        long epoch = data.optLong("epoch", 0);
        String next = data.optString("next", prefs.getString("widget_next_prayer_name", ""));
        if (epoch == 0) {
            try { epoch = Long.parseLong(prefs.getString("widget_next_prayer_epoch", "0")); }
            catch (NumberFormatException ignored) { epoch = 0; }
        }
        JSONObject upcoming = data.optJSONObject("upcoming");
        if (upcoming == null) upcoming = times; // Payload saved by builds before Phase 4.
        if (epoch <= now && upcoming != null) {
            long earliest = Long.MAX_VALUE;
            for (String prayer : PRAYERS) {
                long candidate = upcoming.optLong(prayer);
                if (candidate > now && candidate < earliest) {
                    earliest = candidate;
                    next = prayer;
                    epoch = candidate;
                }
            }
        }
        int index = java.util.Arrays.asList(PRAYERS).indexOf(next);
        boolean valid = epoch > now && index >= 0;
        Locale locale = c.getResources().getConfiguration().getLocales().get(0);
        if ("ar".equals(locale.getLanguage())) {
            locale = new Locale.Builder().setLocale(locale).setUnicodeLocaleKeyword("nu", "arab").build();
        }
        SimpleDateFormat clock = new SimpleDateFormat(data.optBoolean("clock24") ? "HH:mm" : "h:mm a", locale);
        card.setInt(R.id.widget_root, "setBackgroundResource", horizon ? R.drawable.widget_green :
            (dark ? R.drawable.widget_table_dark : R.drawable.widget_table_light));
        card.setViewVisibility(R.id.motif, horizon || arch ? View.VISIBLE : View.GONE);
        if (tall) card.setViewVisibility(R.id.brand_mark, !horizon && !arch ? View.VISIBLE : View.GONE);
        if (horizon || arch) {
            card.setImageViewResource(R.id.motif, horizon ? R.drawable.widget_mosque : R.drawable.widget_arch_motif);
        }
        card.setTextColor(R.id.tv_title, c.getColor(horizon ? R.color.widget_on_hero_muted : R.color.widget_muted));
        card.setTextColor(R.id.tv_prayer_name, c.getColor(horizon ? R.color.widget_on_hero : R.color.widget_forest));
        card.setTextColor(R.id.tv_time, c.getColor(horizon ? R.color.widget_on_hero :
            (arch ? R.color.widget_gold : R.color.widget_ink)));
        card.setTextColor(R.id.tv_countdown, c.getColor(horizon ? R.color.widget_hero_gold : R.color.widget_accent));
        if (arch && valid) {
            card.setInt(R.id.tv_time, "setBackgroundResource", dark ? R.drawable.widget_pill_dark : R.drawable.widget_pill_light);
            int pad = Math.round(8 * c.getResources().getDisplayMetrics().density);
            card.setViewPadding(R.id.tv_time, pad, 0, pad, 0);
        }
        String label = c.getString(valid ? R.string.widget_next : R.string.widget_empty);
        card.setTextViewText(R.id.tv_title, valid ? label.toUpperCase(locale) : label);
        card.setTextViewTextSize(R.id.tv_prayer_name, TypedValue.COMPLEX_UNIT_SP,
            valid ? (tall ? 34 : (wide ? 26 : 22)) : 16);
        card.setTextViewText(R.id.tv_prayer_name, c.getString(valid ? NAMES[index] : R.string.widget_location));
        card.setTextViewText(R.id.tv_time, valid ? clock.format(new Date(epoch)) : "");
        card.setTextViewText(R.id.tv_countdown, valid ? remaining(c, locale, (epoch - now + 59999) / 60000) : "");
        if (wide) {
            card.removeAllViews(R.id.table);
            card.setViewVisibility(R.id.table, View.GONE);
            card.setViewVisibility(R.id.divider, View.GONE);
        }
        if (wide && !horizon && !arch && height >= 94 * c.getResources().getConfiguration().fontScale && times != null) {
            SimpleDateFormat day = new SimpleDateFormat("yyyyMMdd", Locale.ROOT);
            long dhuhr = times.optLong("Dhuhr");
            if (dhuhr > 0 && day.format(new Date(now)).equals(day.format(new Date(dhuhr)))) {
                card.setViewVisibility(R.id.divider, View.VISIBLE);
                card.setInt(R.id.divider, "setBackgroundColor", c.getColor(R.color.widget_divider));
                card.setViewVisibility(R.id.table, View.VISIBLE);
                for (int i = 0; i < PRAYERS.length; i++) {
                    RemoteViews cell = new RemoteViews(c.getPackageName(), R.layout.widget_prayer_cell);
                    long value = times.optLong(PRAYERS[i]);
                    boolean active = valid && index == i && day.format(new Date(epoch)).equals(day.format(new Date(now)));
                    cell.setTextViewText(R.id.cell_name, c.getString(NAMES[i]));
                    cell.setTextViewText(R.id.cell_time, value > 0 ? clock.format(new Date(value)) : "—");
                    cell.setViewVisibility(R.id.indicator, active ? View.VISIBLE : View.INVISIBLE);
                    cell.setInt(R.id.indicator, "setBackgroundColor", c.getColor(R.color.widget_gold));
                    cell.setInt(R.id.cell, "setBackgroundResource", active ?
                        (dark ? R.drawable.widget_active_dark : R.drawable.widget_active_light) : 0);
                    cell.setTextColor(R.id.cell_name, c.getColor(active ? R.color.widget_accent : R.color.widget_muted));
                    cell.setTextColor(R.id.cell_time, c.getColor(active ? R.color.widget_accent : R.color.widget_ink));
                    card.addView(R.id.table, cell);
                }
            }
        }
        Intent open = new Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
            .setClass(c, MainActivity.class).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
        card.setOnClickPendingIntent(R.id.widget_root, PendingIntent.getActivity(c, 0, open, PendingIntent.FLAG_IMMUTABLE));
        manager.updateAppWidget(id, card);
    }

    private static String remaining(Context c, Locale locale, long minutes) {
        if (minutes < 60) return String.format(locale, c.getString(R.string.widget_remaining), minutes);
        int format = minutes % 60 == 0 ? R.string.widget_remaining_hours : R.string.widget_remaining_hours_minutes;
        return String.format(locale, c.getString(format), minutes / 60, minutes % 60);
    }

    private static Context themedContext(Context c) {
        // The legacy shared_preferences Android backend prefixes Dart keys with "flutter.".
        String mode = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
            .getString("flutter.app_theme_mode", "system");
        if (!"light".equals(mode) && !"dark".equals(mode)) return c;
        Configuration config = new Configuration(c.getResources().getConfiguration());
        config.uiMode = (config.uiMode & ~Configuration.UI_MODE_NIGHT_MASK) |
            ("dark".equals(mode) ? Configuration.UI_MODE_NIGHT_YES : Configuration.UI_MODE_NIGHT_NO);
        return c.createConfigurationContext(config);
    }
}
