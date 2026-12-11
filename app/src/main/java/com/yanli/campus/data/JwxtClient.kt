package com.yanli.campus.data

import android.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.Cookie
import okhttp3.CookieJar
import okhttp3.FormBody
import okhttp3.HttpUrl
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import okhttp3.Response
import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener
import org.jsoup.Jsoup
import org.jsoup.nodes.Document
import java.math.BigInteger
import java.security.KeyFactory
import java.security.spec.RSAPublicKeySpec
import java.time.LocalDate
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.util.concurrent.TimeUnit
import javax.crypto.Cipher
import kotlin.math.abs

const val JWXT_BASE = "https://jwxt.yitsd.edu.cn"
private const val OFFICIAL_CALENDAR_INDEX = "https://jiaowu.yitsd.edu.cn/zlxz/xl.htm"
private val CALENDAR_CANDIDATES = listOf(
    "/jwglxt/xlcx/xlcx_cxXl.html?gnmkdm=N2151&layout=default",
    "/jwglxt/xtgl/xl_cxXl.html?gnmkdm=N2151&layout=default",
    "/jwglxt/xl/xl_cxXl.html?gnmkdm=N2151&layout=default",
    "/jwglxt/xlxq/xlxq_cxXlxq.html?gnmkdm=N2151&layout=default",
    "/jwglxt/jxgl/xl_cxXl.html?gnmkdm=N2151&layout=default",
)
private val MENU_CLICK = Regex("clickMenu" + "\\s*\\(\\s*'([^']*)'\\s*,\\s*'([^']*)'\\s*,\\s*'([^']*)'")
private val MENU_LINK = Regex("<a[^>]+href=\"([^\"]+)\"[^>]*>([^<]{0,30})</a>")
private val FILE_EXT = Regex("\\.(pdf|xlsx?|docx?)$", RegexOption.IGNORE_CASE)
private const val UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36"

class JwxtException(val code: String, message: String) : Exception(message)

private data class CalendarHoliday(val name: String, val start: LocalDate, val end: LocalDate)

class JwxtClient(private val store: Store) {
    private val cookieLock = Any()
    private val cookieJar = linkedMapOf<String, String>().apply { putAll(store.cookies) }

    private val http = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(25, TimeUnit.SECONDS)
        .followRedirects(true)
        .cookieJar(object : CookieJar {
            override fun saveFromResponse(url: HttpUrl, cookies: List<Cookie>) {
                synchronized(cookieLock) {
                    cookies.forEach { cookieJar[it.name] = it.value }
                    store.cookies = cookieJar.toMap()
                }
            }

            override fun loadForRequest(url: HttpUrl): List<Cookie> = synchronized(cookieLock) {
                cookieJar.mapNotNull { (k, v) -> Cookie.parse(url, "$k=$v") }
            }
        })
        .build()

    fun hasSession(): Boolean = synchronized(cookieLock) { cookieJar.isNotEmpty() }

    fun cookieHeader(): String = synchronized(cookieLock) {
        cookieJar.entries.joinToString("; ") { "${it.key}=${it.value}" }
    }

    fun clearSession() {
        synchronized(cookieLock) {
            cookieJar.clear()
            store.cookies = emptyMap()
        }
    }

    private fun absolute(path: String): String =
        if (path.startsWith("http")) path else JWXT_BASE + if (path.startsWith("/")) path else "/$path"

    private fun request(
        path: String,
        method: String = "GET",
        form: Map<String, String>? = null,
        referer: String? = null,
        headers: Map<String, String> = emptyMap(),
    ): Response {
        val builder = Request.Builder()
            .url(absolute(path))
            .header("User-Agent", UA)
            .header("Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8")
            .header("Accept-Language", "zh-CN,zh;q=0.9,en;q=0.6")
        if (referer != null) builder.header("Referer", referer)
        headers.forEach { (k, v) -> builder.header(k, v) }
        val cookieText = cookieHeader()
        if (cookieText.isNotEmpty()) builder.header("Cookie", cookieText)
        if (form != null) {
            val body = FormBody.Builder()
            form.forEach { (k, v) -> body.add(k, v) }
            builder.post(body.build())
        } else if (method == "POST") {
            builder.post(ByteArray(0).toRequestBody("application/x-www-form-urlencoded".toMediaType()))
        }
        return http.newCall(builder.build()).execute()
    }

    private fun Response.textSafe(): String = body?.string().orEmpty()

    suspend fun login(username: String, password: String): Profile = withContext(Dispatchers.IO) {
        if (username.isBlank() || password.isBlank()) throw JwxtException("EMPTY_CREDENTIALS", "请输入学号和密码")
        cookieJar.clear()
        store.cookies = emptyMap()
        val loginPath = "/jwglxt/xtgl/login_slogin.html"
        val page = request(loginPath).use { it.textSafe() }
        if (!page.contains("login_slogin")) throw JwxtException("PAGE_UNREACHABLE", "教务系统登录页无法访问，请确认网络或系统是否维护中")
        val doc = Jsoup.parse(page)
        val csrf = doc.selectFirst("input[name=csrftoken]")?.attr("value").orEmpty()
        if (csrf.isBlank()) throw JwxtException("NO_CSRF", "未获取到登录令牌（csrftoken），教务系统可能已改版")
        val form = doc.selectFirst("form#loginForm") ?: doc.selectFirst("form[action*=login_slogin]")
        val hidden = linkedMapOf<String, String>()
        (form?.select("input[type=hidden][name]") ?: doc.select("input[type=hidden][name]")).forEach {
            val name = it.attr("name")
            if (name.isNotBlank() && name != "mm") hidden[name] = it.attr("value")
        }
        val pkText = request(
            "/jwglxt/xtgl/login_getPublicKey.html?time=${System.currentTimeMillis()}",
            referer = absolute(loginPath),
            headers = mapOf(
                "X-Requested-With" to "XMLHttpRequest",
                "Accept" to "application/json, text/javascript, */*; q=0.01",
            ),
        ).use { it.textSafe() }
        val pk = runCatching { JSONObject(pkText) }.getOrNull()
            ?: throw JwxtException("NO_PUBLIC_KEY", "获取登录公钥失败，教务系统可能已改版")
        val encrypted = encryptPassword(password, pk.optString("modulus"), pk.optString("exponent"))
        val payload = linkedMapOf<String, String>().apply {
            putAll(hidden)
            put("yhm", username)
            put("mm", encrypted)
            put("csrftoken", csrf)
            put("language", hidden["language"] ?: "zh_CN")
        }
        val text = request(
            loginPath,
            "POST",
            payload,
            referer = absolute(loginPath),
            headers = mapOf("Origin" to JWXT_BASE),
        ).use { it.textSafe() }
        val tips = Jsoup.parse(text).selectFirst("#tips")?.text()?.trim().orEmpty()
        val both = text + tips
        if (Regex("用户名或密码错误|密码错误|用户名不存在|用户不存在|账号不存在|密码不正确").containsMatchIn(both)) {
            throw JwxtException("BAD_CREDENTIALS", tips.ifBlank { "学号或密码错误" })
        }
        if (Regex("超过最大登录失败次数|账号已被锁定|账号被锁|密码错误次数过多|请.*秒后再登").containsMatchIn(both)) {
            throw JwxtException("LOCKED", tips.ifBlank { "登录失败次数过多，账号被临时锁定，请稍后再试" })
        }
        if (!verifySession()) throw JwxtException("LOGIN_FAILED", tips.ifBlank { "登录未成功，请检查学号密码或教务系统状态" })
        fetchProfile(username)
    }

    suspend fun verifySession(): Boolean = withContext(Dispatchers.IO) {
        runCatching {
            request(
                "/jwglxt/xtgl/index_initMenu.html",
                referer = absolute("/jwglxt/xtgl/index.html"),
                headers = mapOf(
                    "X-Requested-With" to "XMLHttpRequest",
                    "Accept" to "application/json, text/javascript, */*; q=0.01",
                ),
            ).use { res ->
                val body = res.textSafe()
                res.isSuccessful && body.isNotBlank() && !body.contains("login_slogin") && !body.contains("用户登录")
            }
        }.getOrDefault(false)
    }

    private fun fetchProfile(username: String): Profile {
        var xh = username
        var xm = ""
        listOf("/jwglxt/xtgl/index_initMenu.html", "/jwglxt/xtgl/index.html").forEach { path ->
            runCatching {
                val text = request(
                    path,
                    referer = absolute("/jwglxt/xtgl/index.html"),
                    headers = mapOf(
                        "X-Requested-With" to "XMLHttpRequest",
                        "Accept" to "text/html, */*; q=0.01",
                    ),
                ).use { it.textSafe() }
                if (xm.isBlank()) {
                    Regex("<span[^>]*id=\"xm\"[^>]*>([^<]{2,20})</span>").find(text)?.groupValues?.get(1)?.let { xm = it.trim() }
                        ?: Regex("姓\\s*名[：:]\\s*([\\u4e00-\\u9fa5·]{2,8})").find(text)?.groupValues?.get(1)?.let { xm = it.trim() }
                }
                if (xh.matches(Regex("\\d+"))) {
                    Regex("<span[^>]*id=\"xh\"[^>]*>([^<]{4,20})</span>").find(text)?.groupValues?.get(1)?.let { xh = it.trim() }
                }
            }
        }
        return Profile(xh = xh, xm = xm)
    }

    suspend fun loadSchedule(semesterValue: String? = null): ScheduleData = withContext(Dispatchers.IO) {
        val landing = "/jwglxt/kbcx/xskbcx_cxXskbcxIndex.html?gnmkdm=N253508&layout=default"
        val html = request(landing, referer = absolute("/jwglxt/xtgl/index_initMenu.html")).use { it.textSafe() }
        val doc = Jsoup.parse(html)
        val semesters = parseSemestersV9(doc)
        if (semesters.isEmpty()) throw JwxtException("SCHEDULE_PAGE", "未识别到学期下拉框，教务系统可能已改版")
        val target = semesters.firstOrNull { it.value == semesterValue }
            ?: semesters.firstOrNull { it.value == currentAcademicSemester().value }
            ?: semesters.firstOrNull { it.selected }
            ?: semesters.first()
        val parts = target.value.split("|")
        if (parts.size != 2) throw JwxtException("SCHEDULE_PAGE", "学期编码异常")
        val yearCandidates = listOf(parts[0]) + parts[0].toIntOrNull()?.let { listOf("$it-${it + 1}") }.orEmpty()
        val termCandidates = listOf(parts[1]) + when (target.termNumber) {
            1 -> listOf("1")
            2 -> listOf("2")
            else -> emptyList()
        }
        var parsed: ScheduleData? = null
        for (year in yearCandidates) {
            for (term in termCandidates) {
                val text = request(
                    "/jwglxt/kbcx/xskbcx_cxXsgrkb.html",
                    "POST",
                    mapOf("xnm" to year, "xqm" to term, "kzlx" to "ck", "xsdm" to "", "kclxdm" to ""),
                    referer = absolute(landing),
                    headers = mapOf(
                        "X-Requested-With" to "XMLHttpRequest",
                        "Accept" to "application/json, text/javascript, */*; q=0.01",
                    ),
                ).use { it.textSafe() }
                parsed = parseScheduleJson(text)
                if (parsed != null && parsed.courses.isNotEmpty()) break
            }
            if (parsed != null && parsed.courses.isNotEmpty()) break
        }
        val data = parsed ?: throw JwxtException("SCHEDULE_PARSE", "课表接口未返回有效数据")
        val termStart = store.termStart.ifBlank { knownTermStart(target.value) }.ifBlank {
            runCatching { loadCalendar(target).termStartDate }.getOrDefault("")
        }
        val start = parseDate(termStart)
        val week = if (start == null) 1 else (ChronoUnit.DAYS.between(start, LocalDate.now()) / 7 + 1).toInt().coerceIn(0, 30)
        data.copy(
            semesters = semesters,
            currentSemester = target,
            termStartDate = termStart,
            currentWeek = week,
            profile = data.profile ?: store.profile,
            fetchedAt = System.currentTimeMillis(),
        )
    }

suspend fun loadCalendar(semester: Semester? = null): CalendarData = withContext(Dispatchers.IO) {
        val target = semester ?: currentAcademicSemester()
        val (discovered, menuLoaded) = discoverCalendarPaths()
        val candidates = if (menuLoaded && discovered.isEmpty()) emptyList() else discovered + CALENDAR_CANDIDATES
        for (path in candidates) {
            val parsed = runCatching { fetchCalendarPage(path) }.getOrNull() ?: continue
            val start = detectTermStart(parsed)
            return@withContext if (start.isNotBlank()) parsed.copy(termStartDate = start) else parsed
        }
        officialCalendar(target) ?: buildTermCalendar(target)
    }

    /** 从教务菜单接口里找“校历”入口，避免盲猜路径必然 404。 */
    private fun discoverCalendarPaths(): Pair<List<String>, Boolean> {
        val urls = mutableListOf<String>()
        var menuLoaded = false
        runCatching {
            val text = request(
                "/jwglxt/xtgl/index_cxMenuList.html",
                "POST",
                referer = absolute("/jwglxt/xtgl/index_initMenu.html"),
                headers = mapOf(
                    "X-Requested-With" to "XMLHttpRequest",
                    "Accept" to "application/json, text/javascript, */*; q=0.01",
                ),
            ).use { it.textSafe() }.trim()
            if (text.startsWith("{") || text.startsWith("[")) {
                walkMenu(runCatching { JSONTokener(text).nextValue() }.getOrNull(), urls)
                menuLoaded = true
            }
        }
        if (!menuLoaded) {
            runCatching {
                val html = request(
                    "/jwglxt/xtgl/index_initMenu.html",
                    referer = absolute("/jwglxt/xtgl/index.html"),
                    headers = mapOf(
                        "X-Requested-With" to "XMLHttpRequest",
                        "Accept" to "application/json, text/javascript, */*; q=0.01",
                    ),
                ).use { it.textSafe() }
                MENU_CLICK.findAll(html).forEach { m ->
                    if (Regex("校历|教学日历").containsMatchIn(m.groupValues[3])) urls += m.groupValues[2]
                }
                MENU_LINK.findAll(html).forEach { m ->
                    if (Regex("校历|教学日历").containsMatchIn(m.groupValues[2])) urls += m.groupValues[1]
                }
            }
        }
        return urls.mapNotNull { toCalendarPath(it) }.distinct() to menuLoaded
    }

    private fun walkMenu(node: Any?, out: MutableList<String>) {
        when (node) {
            is JSONArray -> for (i in 0 until node.length()) walkMenu(node.opt(i), out)
            is JSONObject -> {
                val label = listOf("name", "mc", "menuName", "title", "text", "menuname")
                    .firstNotNullOfOrNull { key -> node.optString(key, "").trim().takeIf { it.isNotBlank() && it != "null" } }
                val url = listOf("url", "menuUrl", "href", "link", "menu_url")
                    .firstNotNullOfOrNull { key -> node.optString(key, "").trim().takeIf { it.isNotBlank() && it != "null" } }
                if (label != null && url != null && Regex("校历|教学日历").containsMatchIn(label)) out += url
                node.keys().forEach { key -> walkMenu(node.opt(key), out) }
            }
        }
    }

    private fun toCalendarPath(raw: String): String? {
        val value = raw.trim()
        if (value.isBlank()) return null
        val path = if (value.startsWith("http")) {
            runCatching { java.net.URI(value).rawPath }.getOrNull().orEmpty()
        } else value.substringBefore('?')
        if (!path.startsWith("/jwglxt/")) return null
        val query = value.substringAfter('?', "")
        val params = query.split('&').filter { it.contains('=') }
            .associate { it.substringBefore('=') to it.substringAfter('=') }.toMutableMap()
        params.putIfAbsent("gnmkdm", "N2151")
        params.putIfAbsent("layout", "default")
        return path + "?" + params.entries.joinToString("&") { "${it.key}=${it.value}" }
    }

    /** 学生账号没有校历菜单时，改用教务处公开发布的学年校历（PDF）。 */
    private fun officialCalendar(target: Semester): CalendarData? = runCatching {
        val year = target.value.substringBefore('|').toIntOrNull() ?: return@runCatching null
        val academic = "$year-${year + 1}"
        val client = OkHttpClient.Builder()
            .connectTimeout(12, TimeUnit.SECONDS)
            .readTimeout(20, TimeUnit.SECONDS)
            .followRedirects(true)
            .build()
        fun fetch(url: String): String? = runCatching {
            client.newCall(
                Request.Builder().url(url).header("User-Agent", UA)
                    .header("Accept", "text/html,application/xhtml+xml,*/*").build(),
            ).execute().use { res -> if (res.isSuccessful) res.body?.string().orEmpty() else null }
        }.getOrNull()

        val indexHtml = fetch(OFFICIAL_CALENDAR_INDEX) ?: return@runCatching null
        val indexDoc = Jsoup.parse(indexHtml, OFFICIAL_CALENDAR_INDEX)
        val yearLinks = indexDoc.select("a[href]").filter { it.text().contains("校历") }
        val chosen = yearLinks.firstOrNull { it.text().contains(academic) }
            ?: yearLinks.firstOrNull { it.text().contains("$year") }
        val detailUrl = chosen?.attr("href")?.takeIf { it.isNotBlank() }
            ?.let { runCatching { java.net.URI(OFFICIAL_CALENDAR_INDEX).resolve(it).toString() }.getOrNull() }
        var fileUrl = ""
        if (detailUrl != null) {
            val detail = fetch(detailUrl)
            if (detail != null) {
                val doc = Jsoup.parse(detail, detailUrl)
                val filePath = doc.select("a[href]").firstOrNull { a ->
                    val href = a.attr("href")
                    href.contains("download.jsp") || FILE_EXT.containsMatchIn(href)
                }?.attr("href").orEmpty()
                fileUrl = runCatching { java.net.URI(detailUrl).resolve(filePath).toString() }.getOrNull().orEmpty()
            }
        }
        client.dispatcher.executorService.shutdown()
        client.connectionPool.evictAll()
        buildTermCalendar(target, officialUrl = fileUrl.ifBlank { detailUrl.orEmpty() })
    }.getOrNull()

    private fun fetchCalendarPage(path: String): CalendarData? {
        val response = request(
            path,
            referer = absolute("/jwglxt/xtgl/index_initMenu.html"),
            headers = mapOf("Accept" to "text/html,application/xhtml+xml,image/*,*/*;q=0.8"),
        )
        return response.use { res ->
            if (!res.isSuccessful) return@use null
            val contentType = res.header("Content-Type").orEmpty()
            if (contentType.startsWith("image/")) {
                return@use CalendarData(kind = "image", title = "校历", imageUrl = res.request.url.toString(), remoteUrl = res.request.url.toString())
            }
            val html = res.textSafe()
            if (!html.contains("<html", true) && !html.contains("<!doctype", true)) return@use null
            val doc = Jsoup.parse(html)
            val title = doc.title().trim().ifBlank { "校历" }
            if (Regex("系统维护|404|页面不存在|not\\s*found", RegexOption.IGNORE_CASE).containsMatchIn(title)) return@use null
            val base = res.request.url

            val images = doc.select("img").mapNotNull { img ->
                val src = img.attr("src").trim()
                if (src.isBlank() || Regex("logo|icon|arrow|bg|avatar|404|error|nophoto|placeholder|loading|blank", RegexOption.IGNORE_CASE).containsMatchIn(src)) return@mapNotNull null
                val width = img.attr("width").toIntOrNull() ?: 0
                val height = img.attr("height").toIntOrNull() ?: 0
                Triple(src, width * height, img.attr("alt"))
            }
            if (images.isNotEmpty()) {
                val preferred = images.firstOrNull { (src, _, alt) ->
                    Regex("xl|calendar|校历", RegexOption.IGNORE_CASE).containsMatchIn("$src$alt")
                } ?: images.maxByOrNull { it.second }
                if (preferred != null) {
                    val url = base.resolve(preferred.first)?.toString() ?: absolute(preferred.first)
                    return@use CalendarData(kind = "image", title = title, imageUrl = url, remoteUrl = url)
                }
            }

            val iframe = doc.selectFirst("iframe[src]")?.attr("src").orEmpty()
            if (iframe.isNotBlank()) {
                val url = base.resolve(iframe)?.toString() ?: absolute(iframe)
                return@use CalendarData(kind = "file", title = title, remoteUrl = url)
            }

            doc.select("a[href]").firstOrNull { a ->
                val href = a.attr("href")
                Regex("\\.(pdf|xls|xlsx|doc|docx|png|jpg|jpeg)$", RegexOption.IGNORE_CASE).containsMatchIn(href) &&
                    Regex("校历|周历|教学|进程").containsMatchIn(a.text() + href)
            }?.let { a ->
                val href = a.attr("href")
                val url = base.resolve(href)?.toString() ?: absolute(href)
                return@use CalendarData(kind = "file", title = a.text().trim().ifBlank { title }, remoteUrl = url)
            }

            var best: org.jsoup.nodes.Element? = null
            var bestScore = 0
            doc.select("table").forEach { table ->
                val text = table.text()
                if (!Regex("周次|星期|周历|月份|日期").containsMatchIn(text)) return@forEach
                val score = table.select("tr").size * 10 + table.select("td").size
                if (score > bestScore) {
                    bestScore = score
                    best = table
                }
            }
            val table = best ?: return@use null
            val rows = table.select("tr").map { tr ->
                tr.select("td,th").map { cell ->
                    cell.text().replace('\u00a0', ' ').replace(Regex("\\s+"), " ").trim()
                }
            }.filter { row -> row.any { it.isNotBlank() } }
            if (rows.isEmpty()) return@use null
            val width = rows.maxOf { it.size }
            val normalized = rows.map { it + List(width - it.size) { "" } }
            val firstText = normalized.first().joinToString(" ")
            val hasHeader = Regex("周次|星期|日期|月份|周").containsMatchIn(firstText) &&
                !Regex("\\d{4}[-/年]").containsMatchIn(firstText.take(20))
            val columns = if (hasHeader) {
                normalized.first().mapIndexed { i, v -> v.ifBlank { "第${i + 1}列" } }
            } else {
                List(width) { i -> "第${i + 1}列" }
            }
            val body = if (hasHeader) normalized.drop(1) else normalized
            if (body.isEmpty()) return@use null
            CalendarData(kind = "table", title = title, columns = columns, rows = body)
        }
    }

    private fun detectTermStart(calendar: CalendarData): String {
        if (calendar.kind != "table" || calendar.rows.isEmpty()) return ""
        val dates = mutableListOf<LocalDate>()
        calendar.rows.forEach { row ->
            row.forEach { cell ->
                parseDate(cell)?.let(dates::add)
                Regex("(\\d{1,2})/(\\d{1,2})").find(cell)?.let { m ->
                    val month = m.groupValues[1].toIntOrNull() ?: return@let
                    val day = m.groupValues[2].toIntOrNull() ?: return@let
                    val year = calendar.termStartDate.take(4).toIntOrNull() ?: LocalDate.now().year
                    runCatching { LocalDate.of(year, month, day) }.getOrNull()?.let(dates::add)
                }
            }
        }
        if (dates.isEmpty()) return ""
        val today = LocalDate.now()
        val best = dates.filter { !it.isAfter(today) && java.time.temporal.ChronoUnit.DAYS.between(it, today) / 7 + 1 in 1..30 }
            .minOrNull()
        return (best ?: dates.minOrNull())?.toString().orEmpty()
    }

    suspend fun loadGrades(): GradeData = withContext(Dispatchers.IO) {
        val pagePath = "/jwglxt/cjcx/cjcx_cxDgXscj.html?gnmkdm=N305005&layout=default"
        val page = request(pagePath, referer = absolute("/jwglxt/xtgl/index_initMenu.html")).use { it.textSafe() }
        if (!page.contains("cjcx")) throw JwxtException("GRADE_PAGE", "成绩页面无法访问，登录可能已失效")
        val all = mutableListOf<GradeRecord>()
        var total = 0
        for (pageNo in 1..20) {
            val text = request(
                "/jwglxt/cjcx/cjcx_cxXsgrcj.html?doType=query",
                "POST",
                mapOf(
                    "xnm" to "", "xqm" to "", "sfzgcj" to "", "cxbkjgcj" to "", "kcbj" to "",
                    "pkey" to "", "zd_fzdm" to "N305005-xs",
                    "queryModel.currentPage" to "$pageNo", "queryModel.showCount" to "100",
                ),
                referer = absolute(pagePath),
                headers = mapOf(
                    "X-Requested-With" to "XMLHttpRequest",
                    "Accept" to "application/json, text/javascript, */*; q=0.01",
                ),
            ).use { it.textSafe() }
            val obj = runCatching { JSONObject(text) }.getOrNull()
                ?: throw JwxtException("GRADE_PARSE", "成绩接口返回的不是有效数据")
            val items = obj.optJSONArray("items") ?: obj.optJSONArray("rows") ?: JSONArray()
            val pageTotal = obj.optString("totalResult").toIntOrNull() ?: items.length()
            if (pageTotal > total) total = pageTotal
            for (i in 0 until items.length()) {
                val item = items.optJSONObject(i) ?: continue
                val name = item.optText("kcmc")
                if (name.isBlank()) continue
                val year = item.optText("xnmmc")
                val term = item.optText("xqmmc")
                val code = item.optText("kch")
                val scoreText = item.optText("cj").ifBlank { item.optText("bfzcj") }
                val score = item.optDoubleOrNull("bfzcj") ?: item.optDoubleOrNull("cj")
                all += GradeRecord(
                    key = item.optText("key").ifBlank { "$year|$term|$code|$name|$i" },
                    academicYear = year, semester = term, courseCode = code, courseName = name,
                    courseType = item.optText("kcxzmc"), credits = item.optDoubleOrNull("xf") ?: 0.0,
                    scoreText = scoreText.ifBlank { "—" }, score = score,
                    gradePoint = item.optDoubleOrNull("jd"), remark = item.optText("cjbz"),
                    examType = item.optText("ksxz").ifBlank { "正常" },
                    courseAttribute = item.optText("kcbj"), courseCategory = item.optText("kclbmc"),
                    teacher = item.optText("jsxm"), department = item.optText("kkbmmc"),
                    degreeCourse = item.optText("sfxwkc") == "是", invalid = item.optText("cjsfzf") == "是",
                )
            }
            if (items.length() == 0) break
            if (total > 0 && all.size >= total) break
        }
        val unique = all.distinctBy { it.key }
        GradeData(records = unique, totalCount = maxOf(total, unique.size), fetchedAt = System.currentTimeMillis())
    }

    suspend fun loadPlan(): PlanRequirement = withContext(Dispatchers.IO) {
        val html = request(
            "/jwglxt/xsxy/xsxyqk_cxXsxyqkIndex.html?gnmkdm=N105515&layout=default",
            referer = absolute("/jwglxt/xtgl/index_initMenu.html"),
            headers = mapOf("X-Requested-With" to "XMLHttpRequest", "Accept" to "text/html, */*; q=0.01"),
        ).use { it.textSafe() }
        if (html.contains("login_slogin") || html.contains("用户登录")) throw JwxtException("PLAN_PAGE", "学业情况页面无法访问，登录可能已失效")
        val root = Regex("<li[^>]*fxfyqjd_id=[\"']\\s*[\"'][^>]*>[\\s\\S]{0,2500}?yqzdxf=[\"']([\\d.]+)[\"']").find(html)?.groupValues?.get(1)?.toDoubleOrNull()
        val fallback = Regex("yqzdxf=[\"']([\\d.]+)[\"']").findAll(html)
            .mapNotNull { it.groupValues[1].toDoubleOrNull() }
            .firstOrNull { it in 60.0..400.0 }
        val total = root ?: fallback ?: throw JwxtException("PLAN_PARSE", "未能从教务学业情况页读取到培养方案总学分")
        if (total !in 60.0..400.0) throw JwxtException("PLAN_PARSE", "培养方案总学分异常")
        PlanRequirement(totalCredits = total, earnedCredits = 0.0, fetchedAt = System.currentTimeMillis())
    }

    private fun parseSemestersV9(doc: Document): List<Semester> {
        val yearSelect = doc.selectFirst("select#xnm") ?: return emptyList()
        val termSelect = doc.selectFirst("select#xqm") ?: return emptyList()
        val years = yearSelect.select("option").mapNotNull { o ->
            val v = o.attr("value").trim()
            if (v.matches(Regex("\\d{4}"))) v to o.text().trim() else null
        }.toMap()
        val terms = termSelect.select("option").mapNotNull { o ->
            val v = o.attr("value").trim()
            if (v.isNotBlank()) v to o.text().trim() else null
        }.toMap()
        if (years.isEmpty() || terms.isEmpty()) return emptyList()
        val selectedYear = yearSelect.select("option[selected]").firstOrNull()?.attr("value") ?: years.keys.first()
        val selectedTerm = termSelect.select("option[selected]").firstOrNull()?.attr("value") ?: terms.keys.first()
        // 教务下拉里包含建校以来的全部学年，这里只保留最近三个学年，避免选择栏出现 2002 年的学期。
        val currentStart = currentAcademicSemester().academicYearStart
        val recentYears = years.keys.filter { key ->
            val value = key.toIntOrNull() ?: return@filter false
            key == selectedYear || (value in (currentStart - 2)..currentStart)
        }
        val list = mutableListOf<Semester>()
        recentYears.forEach { year ->
            terms.forEach { (term, _) ->
                val termNumber = when (term) { "3" -> 1; "12" -> 2; "16" -> 3; else -> 0 }
                val sem = Semester("$year|$term", "$year-${year.toInt() + 1} 第${termNumber}学期", year == selectedYear && term == selectedTerm, termNumber)
                if (!sem.isThirdTerm && sem.chronologicalIndex <= currentAcademicSemester().chronologicalIndex) list += sem
            }
        }
        return list.sortedBy { it.chronologicalIndex }.takeLast(6)
    }

    private fun parseScheduleJson(text: String): ScheduleData? {
        val root = runCatching { JSONObject(text) }.getOrNull() ?: return null
        val arr = root.optJSONArray("kbList") ?: return null
        val xsxx = root.optJSONObject("xsxx")
        val xm = xsxx?.optText("XM").orEmpty()
        val xh = xsxx?.optText("XH").orEmpty()
        val rawCourses = mutableListOf<Course>()
        var maxSection = 12
        for (i in 0 until arr.length()) {
            val item = arr.optJSONObject(i) ?: continue
            val name = item.optText("kcmc")
            if (name.isBlank()) continue
            val day = item.optIntOrNull("xqj") ?: dayFromText(item.optText("xqjmc")) ?: continue
            val sectionText = item.optText("jcor").ifBlank { item.optText("jc") }
            val range = Regex("(\\d{1,2})\\s*[-–~至]\\s*(\\d{1,2})").find(sectionText)
            val start = range?.groupValues?.get(1)?.toIntOrNull()
                ?: Regex("(\\d{1,2})").find(sectionText)?.groupValues?.get(1)?.toIntOrNull()
                ?: continue
            val end = range?.groupValues?.get(2)?.toIntOrNull() ?: start
            if (start < 1 || end < start || end > 20) continue
            val weekText = item.optText("zcd")
            val weeks = expandWeeks(weekText)
            rawCourses += Course(
                id = "c${i + 1}", name = name, teacher = item.optText("xm"), room = item.optText("cdmc"),
                day = day, startSection = start, endSection = end, weeks = weeks, weekText = weekText,
                color = abs(name.hashCode()) % 8,
            )
            if (end > maxSection) maxSection = end
        }
        val merged = mutableListOf<Course>()
        val index = mutableMapOf<String, Int>()
        rawCourses.forEach { course ->
            val key = listOf(course.name, course.day, course.startSection, course.endSection, course.room, course.teacher).joinToString("|")
            val existing = index[key]
            if (existing != null) {
                val old = merged[existing]
                val weeks = (old.weeks + course.weeks).distinct().sorted()
                merged[existing] = old.copy(weeks = weeks, weekText = listOf(old.weekText, course.weekText).filter { it.isNotBlank() }.distinct().joinToString("，"))
            } else {
                index[key] = merged.size
                merged += course
            }
        }
        val days = listOf("一", "二", "三", "四", "五", "六", "日").mapIndexed { i, d -> DayInfo(i + 1, "星期$d", "周$d") }
        val sections = (1..maxSection).map { Section(it, "第${it}节") }
        val profile = Profile(
            xh = xh.ifBlank { store.profile?.xh.orEmpty() }, xm = xm,
            gender = xsxx?.optText("XB").orEmpty(), college = xsxx?.optText("YXMC").orEmpty(),
            major = xsxx?.optText("ZYMC").orEmpty(), className = xsxx?.optText("BJM").orEmpty(),
            gradeYear = xsxx?.optText("NJ").orEmpty(), enrollmentDate = xsxx?.optText("RXRQ").orEmpty(),
            studentStatus = xsxx?.optText("XJZT").orEmpty(),
        )
        return ScheduleData(
            days = days, sections = sections, courses = merged, profile = profile,
            warning = if (merged.isEmpty()) "课表接口返回成功，但本学期没有排课记录" else "",
            fetchedAt = System.currentTimeMillis(),
        )
    }

    private fun buildTermCalendar(semester: Semester, officialUrl: String = ""): CalendarData {
        val startText = store.termStart.ifBlank { knownTermStart(semester.value) }
        val start = parseDate(startText) ?: LocalDate.now().with(java.time.DayOfWeek.MONDAY)
        val year = semester.value.substringBefore('|').toIntOrNull() ?: start.year
        val term = semester.termNumber.coerceIn(1, 2)
        // 2026-2027 第一学期教务处安排 21 周，其余学期按 20 周教学周生成。
        val weeks = if (year == 2026 && term == 1) 21 else 20
        val vacationStart = if (year == 2026 && term == 1) LocalDate.of(2027, 1, 26) else start.plusWeeks(weeks.toLong())
        val holidays = holidaysFor(year, term)
        val fmt = DateTimeFormatter.ofPattern("MM/dd")
        val holidayDates = mutableListOf<String>()
        holidays.forEach { holiday ->
            var day = holiday.start
            while (!day.isAfter(holiday.end)) {
                holidayDates += day.format(fmt)
                day = day.plusDays(1)
            }
        }
        val rows = (1..weeks).map { week ->
            val monday = start.plusWeeks((week - 1).toLong())
            val sunday = monday.plusDays(6)
            val days = (0..6).map { monday.plusDays(it.toLong()).format(fmt) }
            val notes = mutableListOf<String>()
            if (week == 1) notes += "开学"
            holidays.forEach { holiday ->
                if (!holiday.end.isBefore(monday) && !holiday.start.isAfter(sunday)) notes += holiday.name
            }
            if (week == weeks) {
                notes += if (term == 1) "寒假 $vacationStart 起" else "暑假 $vacationStart 起"
            }
            listOf("第${week}周") + days + listOf(notes.joinToString("；"))
        }
        val termName = if (term == 1) "第一" else "第二"
        return CalendarData(
            kind = "table",
            title = "$year-${year + 1}学年${termName}学期教学周历",
            columns = listOf("周次", "周一", "周二", "周三", "周四", "周五", "周六", "周日", "备注"),
            rows = rows,
            termStartDate = start.toString(),
            officialUrl = officialUrl,
            holidayDates = holidayDates,
        )
    }

    private fun holidaysFor(year: Int, term: Int): List<CalendarHoliday> = when (year to term) {
        // 中秋 2026-09-25 起，国庆 10-01 起，元旦 2027-01-01。
        2026 to 1 -> listOf(
            CalendarHoliday("中秋节假期", LocalDate.of(2026, 9, 25), LocalDate.of(2026, 9, 27)),
            CalendarHoliday("国庆节假期", LocalDate.of(2026, 10, 1), LocalDate.of(2026, 10, 7)),
            CalendarHoliday("元旦假期", LocalDate.of(2027, 1, 1), LocalDate.of(2027, 1, 1)),
        )
        2026 to 2 -> listOf(
            CalendarHoliday("清明节假期", LocalDate.of(2027, 4, 3), LocalDate.of(2027, 4, 5)),
            CalendarHoliday("劳动节假期", LocalDate.of(2027, 5, 1), LocalDate.of(2027, 5, 5)),
            CalendarHoliday("端午节假期", LocalDate.of(2027, 6, 9), LocalDate.of(2027, 6, 9)),
        )
        2025 to 1 -> listOf(
            CalendarHoliday("国庆/中秋假期", LocalDate.of(2025, 10, 1), LocalDate.of(2025, 10, 8)),
            CalendarHoliday("元旦假期", LocalDate.of(2026, 1, 1), LocalDate.of(2026, 1, 1)),
        )
        2025 to 2 -> listOf(
            CalendarHoliday("清明节假期", LocalDate.of(2026, 4, 4), LocalDate.of(2026, 4, 6)),
            CalendarHoliday("劳动节假期", LocalDate.of(2026, 5, 1), LocalDate.of(2026, 5, 5)),
            CalendarHoliday("端午节假期", LocalDate.of(2026, 6, 19), LocalDate.of(2026, 6, 21)),
        )
        2024 to 1 -> listOf(
            CalendarHoliday("中秋节假期", LocalDate.of(2024, 9, 15), LocalDate.of(2024, 9, 17)),
            CalendarHoliday("国庆节假期", LocalDate.of(2024, 10, 1), LocalDate.of(2024, 10, 7)),
            CalendarHoliday("元旦假期", LocalDate.of(2025, 1, 1), LocalDate.of(2025, 1, 1)),
        )
        2024 to 2 -> listOf(
            CalendarHoliday("清明节假期", LocalDate.of(2025, 4, 4), LocalDate.of(2025, 4, 6)),
            CalendarHoliday("劳动节假期", LocalDate.of(2025, 5, 1), LocalDate.of(2025, 5, 5)),
            CalendarHoliday("端午节假期", LocalDate.of(2025, 5, 31), LocalDate.of(2025, 6, 2)),
        )
        else -> emptyList()
    }

    private fun currentWeek(start: LocalDate): Int =
        (ChronoUnit.DAYS.between(start, LocalDate.now()) / 7 + 1).toInt().coerceIn(0, 30)

    private fun knownTermStart(value: String): String = when (value) {
        "2026|3" -> "2026-08-31"
        "2026|12" -> "2027-03-09"
        "2025|3" -> "2025-09-01"
        "2025|12" -> "2026-02-23"
        "2024|3" -> "2024-08-26"
        "2024|12" -> "2025-02-24"
        else -> ""
    }

    private fun dayFromText(text: String): Int? = when {
        text.contains("一") -> 1; text.contains("二") -> 2; text.contains("三") -> 3
        text.contains("四") -> 4; text.contains("五") -> 5; text.contains("六") -> 6
        text.contains("日") || text.contains("天") -> 7; else -> null
    }

    private fun expandWeeks(text: String): List<Int> {
        if (text.isBlank()) return emptyList()
        val weeks = mutableListOf<Int>()
        Regex("(\\d{1,2})(?:\\s*[-–~]\\s*(\\d{1,2}))?").findAll(text).forEach { m ->
            val a = m.groupValues[1].toIntOrNull() ?: return@forEach
            val b = m.groupValues[2].toIntOrNull() ?: a
            if (b >= a && b <= 30) weeks += (a..b)
        }
        val odd = text.contains("单")
        val even = text.contains("双")
        return weeks.distinct().filter { (!odd || it % 2 == 1) && (!even || it % 2 == 0) }.sorted()
    }

    private fun encryptPassword(password: String, modulusB64: String, exponentB64: String): String {
        val n = BigInteger(1, Base64.decode(modulusB64.replace(Regex("\\s+"), ""), Base64.DEFAULT))
        val e = BigInteger(1, Base64.decode(exponentB64.replace(Regex("\\s+"), ""), Base64.DEFAULT))
        if (n.bitLength() < 512) throw JwxtException("RSA", "RSA 公钥异常，教务系统可能已改版")
        val key = KeyFactory.getInstance("RSA").generatePublic(RSAPublicKeySpec(n, e))
        val cipher = Cipher.getInstance("RSA/ECB/PKCS1Padding")
        cipher.init(Cipher.ENCRYPT_MODE, key)
        val out = cipher.doFinal(password.toByteArray(Charsets.UTF_8))
        var start = 0
        while (start < out.size - 1 && out[start] == 0.toByte()) start++
        return Base64.encodeToString(out.copyOfRange(start, out.size), Base64.NO_WRAP)
    }

    private fun JSONObject.optText(key: String): String = optString(key, "").trim().let { if (it == "null") "" else it }
    private fun JSONObject.optIntOrNull(key: String): Int? = optString(key).toIntOrNull()
    private fun JSONObject.optDoubleOrNull(key: String): Double? = optString(key).toDoubleOrNull()
}

fun parseDate(text: String): LocalDate? = runCatching { LocalDate.parse(text.take(10)) }.getOrNull()

/** 宽松解析用户输入的日期：支持 2026-08-31、2026/8/31、2026.8.31、2026年8月31日及全角数字。 */
fun parseLooseDate(text: String): LocalDate? {
    val normalized = StringBuilder()
    for (ch in text.trim()) {
        when {
            ch in '０'..'９' -> normalized.append('0' + (ch - '０'))
            ch in '0'..'9' -> normalized.append(ch)
            ch in "-/－／.．。年月日" -> normalized.append('-')
            ch.isWhitespace() -> Unit
            else -> return null
        }
    }
    val parts = normalized.split('-').filter { it.isNotBlank() }
    if (parts.size != 3) return null
    val year = parts[0].toIntOrNull() ?: return null
    val month = parts[1].toIntOrNull() ?: return null
    val day = parts[2].toIntOrNull() ?: return null
    if (year !in 1900..2200 || month !in 1..12 || day !in 1..31) return null
    return runCatching { LocalDate.of(year, month, day) }.getOrNull()
}

fun weekOfTerm(start: LocalDate): Int =
    (ChronoUnit.DAYS.between(start, LocalDate.now()) / 7 + 1).toInt().coerceIn(0, 30)
