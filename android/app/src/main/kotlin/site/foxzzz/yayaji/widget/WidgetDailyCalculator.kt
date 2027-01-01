package site.foxzzz.yayaji.widget

import java.util.Calendar

/**
 * 原生按「出生日期 / 预产期 + 今天」重算年龄与纪念倒计时文案。
 * 口径与 Dart `WidgetBridge` / `nextWidgetMilestone` 保持一致：
 * - 满月按自然月对日（1月31日收敛到2月末），百天为出生第100天，周岁按公历对日（至18岁）；
 * - 未出生且未过预产期时显示预产期倒计时；
 * - 语言取快照 `langCode`（zh / zh_TW / en），与 App 内词典一致。
 */
object WidgetDailyCalculator {
    data class Result(
        val ageTitle: String,
        val milestoneLabel: String,
        val milestoneDays: Int,
        val milestoneDaysText: String,
    )

    fun compute(langCode: String, birthKey: String, dueKey: String, now: Calendar = Calendar.getInstance()): Result {
        val today = midnight(now)
        val birth = parseDay(birthKey)
        if (birth != null && !today.before(birth)) {
            val days = daysBetween(birth, today)
            val age = ageText(langCode, birth, today, days)
            val ms = nextMilestone(langCode, birth, today)
            return Result(age, ms?.first.orEmpty(), ms?.second ?: 0, ms?.let { daysLeftText(langCode, it.second) }.orEmpty())
        }
        val due = parseDay(dueKey)
        if (due != null && !today.after(due)) {
            val left = daysBetween(today, due)
            return Result(
                tr(langCode, "未出生", "未出生", "Not born yet"),
                tr(langCode, "预产期", "預產期", "Due date"),
                left,
                daysLeftText(langCode, left),
            )
        }
        return Result("", "", 0, "")
    }

    private fun midnight(cal: Calendar): Calendar = (cal.clone() as Calendar).apply {
        set(Calendar.HOUR_OF_DAY, 0)
        set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0)
        set(Calendar.MILLISECOND, 0)
    }

    private fun parseDay(key: String): Calendar? {
        if (key.length != 10 || key[4] != '-' || key[7] != '-') return null
        val y = key.substring(0, 4).toIntOrNull() ?: return null
        val m = key.substring(5, 7).toIntOrNull() ?: return null
        val d = key.substring(8, 10).toIntOrNull() ?: return null
        if (m !in 1..12 || d !in 1..31) return null
        val cal = Calendar.getInstance().apply {
            isLenient = false
            set(y, m - 1, d, 0, 0, 0)
        }
        return try {
            cal.time
            cal
        } catch (_: Exception) {
            null
        }
    }

    private fun daysBetween(from: Calendar, to: Calendar): Int {
        val ms = to.timeInMillis - from.timeInMillis
        return Math.round(ms / 86_400_000.0).toInt()
    }

    private fun addCalendarMonths(base: Calendar, months: Int): Calendar {
        val y = base.get(Calendar.YEAR)
        val m = base.get(Calendar.MONTH)
        val day = base.get(Calendar.DAY_OF_MONTH)
        val total = (y * 12 + m) + months
        val ny = total / 12
        val nm = total % 12
        val cal = Calendar.getInstance().apply { set(ny, nm, 1, 0, 0, 0) }
        val lastDay = cal.getActualMaximum(Calendar.DAY_OF_MONTH)
        cal.set(Calendar.DAY_OF_MONTH, minOf(day, lastDay))
        return cal
    }

    private fun nextMilestone(langCode: String, birth: Calendar, today: Calendar): Pair<String, Int>? {
        val candidates = mutableListOf<Pair<String, Calendar>>()
        candidates.add(tr(langCode, "满月", "滿月", "Full month") to addCalendarMonths(birth, 1))
        candidates.add(tr(langCode, "百天", "百天", "100 days") to (birth.clone() as Calendar).apply { add(Calendar.DAY_OF_YEAR, 99) })
        for (n in 1..18) {
            val label = when (langCode) {
                "en" -> "${n}th birthday"
                "zh_TW" -> "$n 週歲"
                else -> "$n 周岁"
            }
            // 与 Dart DateTime(b.year + n, b.month, b.day) 一致：闰年 2/29 溢出到 3/1。
            val cal = Calendar.getInstance().apply { set(birth.get(Calendar.YEAR) + n, birth.get(Calendar.MONTH), birth.get(Calendar.DAY_OF_MONTH), 0, 0, 0) }
            candidates.add(label to cal)
        }
        var best: Pair<String, Int>? = null
        for ((label, date) in candidates) {
            val days = daysBetween(today, date)
            if (days < 0) continue
            if (best == null || days < best.second) best = label to days
        }
        return best
    }

    private fun ageText(langCode: String, birth: Calendar, today: Calendar, days: Int): String {
        var years = today.get(Calendar.YEAR) - birth.get(Calendar.YEAR)
        var months = today.get(Calendar.MONTH) - birth.get(Calendar.MONTH)
        var remDays = today.get(Calendar.DAY_OF_MONTH) - birth.get(Calendar.DAY_OF_MONTH)
        if (remDays < 0) {
            months -= 1
            val prev = today.clone() as Calendar
            prev.add(Calendar.MONTH, -1)
            remDays += prev.getActualMaximum(Calendar.DAY_OF_MONTH)
        }
        if (months < 0) {
            years -= 1
            months += 12
        }
        return if (years > 0) {
            when {
                langCode == "en" -> if (remDays > 0 || months == 0) "${years}y ${months}m ${remDays}d" else "${years}y ${months}m"
                langCode == "zh_TW" -> if (remDays > 0 || months == 0) "$years 歲 $months 個月 $remDays 天" else "$years 歲 $months 個月"
                else -> if (remDays > 0 || months == 0) "$years 岁 $months 个月 $remDays 天" else "$years 岁 $months 个月"
            }
        } else {
            when (langCode) {
                "en" -> "$days days old"
                "zh_TW" -> "出生 $days 天"
                else -> "出生 $days 天"
            }
        }
    }

    private fun daysLeftText(langCode: String, days: Int): String {
        if (days <= 0) return tr(langCode, "就在今天", "就在今天", "Today!")
        return tr(langCode, "还有 $days 天", "還有 $days 天", "$days days to go")
    }

    private fun tr(lang: String, zh: String, tw: String, en: String): String = when (lang) {
        "en" -> en
        "zh_TW" -> tw
        else -> zh
    }
}
