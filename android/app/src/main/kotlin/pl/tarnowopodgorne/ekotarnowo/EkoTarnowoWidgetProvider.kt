package pl.tarnowopodgorne.ekotarnowo

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews

class EkoTarnowoWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            val widgetData = context.getSharedPreferences(
                "HomeWidgetPreferences",
                Context.MODE_PRIVATE
            )
            val compactMode = widgetData.getBoolean("compact_mode", false)
            val layoutId = if (compactMode) {
                R.layout.eko_tarnowo_widget_compact
            } else {
                R.layout.eko_tarnowo_widget
            }

            val views = RemoteViews(context.packageName, layoutId).apply {
                val location = widgetData.getString("location_title", "Tarnowo Podgórne")
                val nextTitle = widgetData.getString("next_title", "Otwórz EkoTarnowo")
                val nextDate = widgetData.getString("next_date", "")
                val nextCountdown = widgetData.getString("next_countdown", "")
                val secondLine = widgetData.getString("second_line", "")
                val thirdLine = widgetData.getString("third_line", "")

                setTextViewText(R.id.widget_location, location)
                setTextViewText(R.id.widget_next_title, nextTitle)
                setTextViewText(R.id.widget_next_date, nextDate)

                if (nextCountdown.isNullOrEmpty()) {
                    setViewVisibility(R.id.widget_countdown, View.GONE)
                } else {
                    setViewVisibility(R.id.widget_countdown, View.VISIBLE)
                    setTextViewText(R.id.widget_countdown, nextCountdown)
                }

                if (!compactMode) {
                    val hasExtra = !secondLine.isNullOrEmpty() || !thirdLine.isNullOrEmpty()
                    if (!hasExtra) {
                        setViewVisibility(R.id.widget_extra_box, View.GONE)
                    } else {
                        setViewVisibility(R.id.widget_extra_box, View.VISIBLE)
                        if (secondLine.isNullOrEmpty()) {
                            setViewVisibility(R.id.widget_second_line, View.GONE)
                        } else {
                            setViewVisibility(R.id.widget_second_line, View.VISIBLE)
                            setTextViewText(R.id.widget_second_line, secondLine)
                        }
                        if (thirdLine.isNullOrEmpty()) {
                            setViewVisibility(R.id.widget_third_line, View.GONE)
                        } else {
                            setViewVisibility(R.id.widget_third_line, View.VISIBLE)
                            setTextViewText(R.id.widget_third_line, thirdLine)
                        }
                    }
                }

                val launchIntent = Intent(context, MainActivity::class.java)
                val pendingIntent = PendingIntent.getActivity(
                    context,
                    0,
                    launchIntent,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
                setOnClickPendingIntent(R.id.widget_root, pendingIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
