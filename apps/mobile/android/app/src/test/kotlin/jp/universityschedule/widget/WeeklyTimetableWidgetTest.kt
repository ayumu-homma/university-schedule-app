package jp.universityschedule.widget

import android.content.Context
import android.view.View
import android.view.ViewGroup
import android.widget.RemoteViews
import android.widget.TextView
import jp.universityschedule.app.R
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.RuntimeEnvironment
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35])
class WeeklyTimetableWidgetTest {
    private val context: Context = RuntimeEnvironment.getApplication()
    private val longTitle = "アルゴリズムとデータ構造Ⅰ"
    private val monday = TimetableCell(1, 2, longTitle, "A101", "unischedule://course/algo")
    private val tuesday = TimetableCell(2, 1, "Academic English", "B203", "unischedule://course/english")
    private val wednesday = TimetableCell(3, 1, "演習", "第２実習室", "unischedule://course/lab")

    @Test
    fun roomGetsItsOwnLineAndWeekdaysUseJapaneseNames() {
        val grid = rendered(monday, tuesday, wednesday).apply(context, null)
        val mondayView = grid.findViewById<ViewGroup>(R.id.widget_cell_2_1)
        val title = mondayView.findViewById<TextView>(R.id.widget_course_title)
        val room = mondayView.findViewById<TextView>(R.id.widget_course_room)

        assertEquals(longTitle, title.text.toString())
        assertEquals(1, title.maxLines)
        assertEquals("A101", room.text.toString())
        assertEquals(1, room.maxLines)
        assertEquals(View.IMPORTANT_FOR_ACCESSIBILITY_NO, room.importantForAccessibility)
        assertEquals("$longTitle、A101、月曜2限", mondayView.contentDescription.toString())

        val tuesdayView = grid.findViewById<ViewGroup>(R.id.widget_cell_1_2)
        assertEquals("B203", tuesdayView.findViewById<TextView>(R.id.widget_course_room).text.toString())
        assertEquals("Academic English、B203、火曜1限", tuesdayView.contentDescription.toString())
        val wednesdayView = grid.findViewById<ViewGroup>(R.id.widget_cell_1_3)
        assertEquals("演習", wednesdayView.findViewById<TextView>(R.id.widget_course_title).text.toString())
        assertEquals("第２実習室", wednesdayView.findViewById<TextView>(R.id.widget_course_room).text.toString())
        assertEquals("演習、第２実習室、水曜1限", wednesdayView.contentDescription.toString())
        assertEquals("金曜5限に授業を追加", grid.findViewById<View>(R.id.widget_cell_5_5).contentDescription.toString())
        assertEquals(0, grid.findViewById<ViewGroup>(R.id.widget_cell_5_5).childCount)
    }

    @Test
    fun reapplyingChangedAndRedactedSnapshotReplacesOldCellContent() {
        val grid = rendered(monday, tuesday).apply(context, null)
        val mondayView = grid.findViewById<ViewGroup>(R.id.widget_cell_2_1)

        rendered(monday.copy(room = "C207"), tuesday).reapply(context, grid)
        assertEquals(1, mondayView.childCount)
        assertEquals("C207", mondayView.findViewById<TextView>(R.id.widget_course_room).text.toString())
        assertEquals("$longTitle、C207、月曜2限", mondayView.contentDescription.toString())
        val tuesdayView = grid.findViewById<ViewGroup>(R.id.widget_cell_1_2)
        assertEquals("B203", tuesdayView.findViewById<TextView>(R.id.widget_course_room).text.toString())

        rendered(monday.copy(room = null), privacyMode = "title").reapply(context, grid)
        assertNull(mondayView.findViewById<TextView>(R.id.widget_course_room))
        assertEquals(2, mondayView.findViewById<TextView>(R.id.widget_course_title).maxLines)
        assertEquals("$longTitle、月曜2限", mondayView.contentDescription.toString())
        assertEquals("火曜1限に授業を追加", tuesdayView.contentDescription.toString())
        assertEquals(0, tuesdayView.childCount)

        rendered(monday.copy(title = "予定あり", room = null), privacyMode = "busyOnly").reapply(context, grid)
        assertEquals("予定あり、月曜2限", mondayView.contentDescription.toString())
        assertEquals("予定あり", mondayView.findViewById<TextView>(R.id.widget_course_title).text.toString())
        assertNull(mondayView.findViewById<TextView>(R.id.widget_course_room))
        assertTrue(mondayView.hasOnClickListeners())
    }

    @Test
    fun roomStaysWithinCellAtFourByFourWidth() {
        val grid = rendered(monday, tuesday).apply(context, null)
        val density = context.resources.displayMetrics.density
        val width = (360 * density).toInt()
        val height = (440 * density).toInt()
        grid.measure(
            View.MeasureSpec.makeMeasureSpec(width, View.MeasureSpec.EXACTLY),
            View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY),
        )
        grid.layout(0, 0, width, height)
        val cell = grid.findViewById<ViewGroup>(R.id.widget_cell_2_1)
        val title = cell.findViewById<TextView>(R.id.widget_course_title)
        val room = cell.findViewById<TextView>(R.id.widget_course_room)
        assertNotNull(title.layout)
        assertEquals(1, title.layout.lineCount)
        assertEquals(1, room.layout.lineCount)
        assertEquals(0, room.layout.getEllipsisCount(0))
        assertTrue(room.height > 0 && title.bottom <= room.top)
        assertTrue(title.height + room.height <= cell.height - cell.paddingTop - cell.paddingBottom)
    }

    private fun rendered(vararg cells: TimetableCell, privacyMode: String = "titleAndRoom"): RemoteViews {
        val snapshot = TimetableSnapshot(
            generatedAt = "2026-11-29T01:00:00.000Z",
            weekStart = "2026-11-23",
            timezone = "Asia/Tokyo",
            privacyMode = privacyMode,
            periods = (1..5).map { TimetablePeriod(it, "09:00", "10:00") },
            cells = cells.associateBy { it.weekday to it.periodNo },
        )
        return RemoteViews(context.packageName, R.layout.weekly_timetable_widget).also {
            WeeklyTimetableWidget.renderSnapshot(context, it, snapshot)
        }
    }
}
