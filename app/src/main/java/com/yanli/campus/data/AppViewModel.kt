package com.yanli.campus.data

import android.app.Application
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import androidx.lifecycle.AndroidViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import okhttp3.OkHttpClient
import okhttp3.Request
import org.json.JSONObject
import java.time.LocalDate
import java.util.concurrent.TimeUnit

class AppViewModel(app: Application) : AndroidViewModel(app) {
    val store = Store(app)
    private val jwxt = JwxtClient(store)
    private val electricity = ElectricityClient()
    private val jwxtLock = Mutex()

    var profile by mutableStateOf<Profile?>(null)
        private set
    var schedule by mutableStateOf<ScheduleData?>(null)
        private set
    var calendar by mutableStateOf<CalendarData?>(null)
        private set
    var grades by mutableStateOf<GradeData?>(null)
        private set
    var plan by mutableStateOf<PlanRequirement?>(null)
        private set

    var tab by mutableStateOf(0)
    var loggingIn by mutableStateOf(false)
        private set
    var loginError by mutableStateOf("")
        private set
    var loadingSchedule by mutableStateOf(false)
        private set
    var loadingCalendar by mutableStateOf(false)
        private set
    var loadingGrades by mutableStateOf(false)
        private set
    var loadingPlan by mutableStateOf(false)
        private set
    var scheduleError by mutableStateOf("")
        private set
    var calendarError by mutableStateOf("")
        private set
    var gradesError by mutableStateOf("")
        private set
    var planError by mutableStateOf("")
        private set
    var toast by mutableStateOf("")
        private set

    var themeMode by mutableStateOf(store.themeMode)
        private set
    var termStart by mutableStateOf(store.termStart)
        private set
    var autoLogin by mutableStateOf(store.autoLogin)

    var binding by mutableStateOf(store.binding)
        private set
    var meters by mutableStateOf<List<ElectricityMeter>>(emptyList())
        private set
    var electricityLoading by mutableStateOf(false)
        private set
    var electricityError by mutableStateOf("")
        private set
    var bindingInvalid by mutableStateOf(false)
        private set
    var projects by mutableStateOf<List<ElectricityProject>>(emptyList())
        private set
    var rooms by mutableStateOf<List<ElectricityRoom>>(emptyList())
        private set
    var roomSearching by mutableStateOf(false)
        private set
    var bindError by mutableStateOf("")
        private set
    var bindingInProgress by mutableStateOf(false)
        private set
    var updateMessage by mutableStateOf("")
        private set
    var checkingUpdate by mutableStateOf(false)
        private set

    val isDemo: Boolean get() = profile?.demo == true
    val isLoggedIn: Boolean get() = profile != null

    init {
        profile = store.profile
        schedule = store.schedule
        // 旧版本的 3 列周历缓存直接丢弃，避免升级后仍显示旧布局。
        calendar = store.calendar?.takeIf { it.kind != "table" || it.columns.size >= 9 }
        grades = store.grades
        plan = store.plan
        if (profile != null) {
            val cached = schedule
            if (cached != null && cached.termStartDate.isBlank()) {
                schedule = cached.copy(termStartDate = termStart, currentWeek = weekOfTermOrZero(termStart))
            }
            if (store.autoLogin && jwxt.hasSession() && profile?.demo != true) refreshAll(silent = true)
            refreshElectricity(silent = true)
        }
    }

    fun cookieHeader(): String = jwxt.cookieHeader()

    fun clearToast() { toast = "" }
    fun clearLoginError() { loginError = "" }
    fun clearBindError() { bindError = "" }
    fun clearUpdateMessage() { updateMessage = "" }

    fun login(username: String, password: String, auto: Boolean) {
        if (loggingIn) return
        viewModelScope.launch {
            loggingIn = true
            loginError = ""
            try {
                val p = jwxtLock.withLock { jwxt.login(username.trim(), password) }
                store.autoLogin = auto
                store.lastUsername = username.trim()
                store.profile = p
                profile = p
                tab = 0
                refreshAll()
            } catch (e: Exception) {
                loginError = e.message ?: "登录失败，请稍后重试"
            } finally {
                loggingIn = false
            }
        }
    }

    fun enterDemo() {
        profile = DemoData.schedule().profile
        schedule = DemoData.schedule()
        calendar = DemoData.calendar()
        grades = DemoData.grades()
        plan = DemoData.requirement()
        tab = 0
        toast = "当前为演示模式，数据均为示例"
    }

    fun logout() {
        jwxt.clearSession()
        store.clearUserData()
        profile = null
        schedule = null
        calendar = null
        grades = null
        plan = null
        binding = null
        meters = emptyList()
        bindingInvalid = false
        tab = 0
        loginError = ""
        scheduleError = ""
        gradesError = ""
        calendarError = ""
        planError = ""
        electricityError = ""
    }

    fun refreshAll(silent: Boolean = false) {
        if (profile?.demo == true) return
        refreshSchedule(silent = silent)
        refreshCalendar(silent = silent)
        refreshGrades()
        refreshPlan()
    }

    fun refreshSchedule(semesterValue: String? = null, silent: Boolean = false) {
        if (profile?.demo == true) return
        if (loadingSchedule) return
        viewModelScope.launch {
            loadingSchedule = true
            scheduleError = ""
            try {
                val data = jwxtLock.withLock { jwxt.loadSchedule(semesterValue) }
                schedule = data
                if (data.profile != null && data.profile.xm.isNotBlank()) {
                    profile = data.profile.copy(demo = false)
                    store.profile = profile
                }
                store.schedule = data
                if (data.warning.isNotBlank() && !silent) toast = data.warning
            } catch (e: Exception) {
                scheduleError = e.message ?: "课表加载失败"
            } finally {
                loadingSchedule = false
            }
        }
    }

    fun refreshCalendar(silent: Boolean = false, semester: Semester? = null) {
        if (profile?.demo == true) return
        if (loadingCalendar) return
        viewModelScope.launch {
            loadingCalendar = true
            calendarError = ""
            try {
                val data = jwxtLock.withLock { jwxt.loadCalendar(semester ?: schedule?.currentSemester) }
                calendar = data
                store.calendar = data
                val current = schedule
                if (current != null && current.termStartDate.isBlank() && data.termStartDate.isNotBlank()) {
                    schedule = current.copy(
                        termStartDate = data.termStartDate,
                        currentWeek = weekOfTerm(parseDate(data.termStartDate) ?: LocalDate.now()),
                    )
                }
                if (data.warning.isNotBlank() && !silent) toast = data.warning
            } catch (e: Exception) {
                calendarError = e.message ?: "校历加载失败"
            } finally {
                loadingCalendar = false
            }
        }
    }

    fun refreshGrades() {
        if (profile?.demo == true) return
        if (loadingGrades) return
        viewModelScope.launch {
            loadingGrades = true
            gradesError = ""
            try {
                val data = jwxtLock.withLock { jwxt.loadGrades() }
                grades = data
                store.grades = data
            } catch (e: Exception) {
                gradesError = e.message ?: "成绩加载失败"
            } finally {
                loadingGrades = false
            }
        }
    }

    fun refreshPlan() {
        if (profile?.demo == true) return
        if (loadingPlan) return
        viewModelScope.launch {
            loadingPlan = true
            planError = ""
            try {
                val p = jwxtLock.withLock { jwxt.loadPlan() }
                val earned = earnedCredits(grades?.records.orEmpty())
                plan = p.copy(earnedCredits = if (p.earnedCredits > 0) p.earnedCredits else earned)
                store.plan = plan
            } catch (e: Exception) {
                planError = e.message ?: "培养方案读取失败"
            } finally {
                loadingPlan = false
            }
        }
    }

    fun clearCache() {
        store.clearCache()
        schedule = null
        calendar = null
        grades = null
        plan = null
        scheduleError = ""
        calendarError = ""
        gradesError = ""
        planError = ""
        toast = "已清除本地缓存"
        if (profile?.demo != true) refreshAll(silent = true)
    }

    fun updateTermStart(value: String): Boolean {
        val date = parseLooseDate(value) ?: parseDate(value) ?: return false
        store.termStart = date.toString()
        termStart = date.toString()
        schedule = schedule?.copy(termStartDate = date.toString(), currentWeek = weekOfTerm(date))
        toast = "开学日期已更新"
        return true
    }

    fun setTheme(mode: String) {
        store.themeMode = mode
        themeMode = mode
    }

    fun updateAutoLogin(value: Boolean) {
        autoLogin = value
        store.autoLogin = value
    }

    fun refreshElectricity(silent: Boolean = false) {
        val b = binding ?: return
        if (electricityLoading) return
        viewModelScope.launch {
            electricityLoading = true
            electricityError = ""
            bindingInvalid = false
            try {
                meters = electricity.loadMeters(b.token)
            } catch (e: ElectricityException) {
                bindingInvalid = e.sessionInvalid
                electricityError = e.message ?: "电费加载失败"
                if (!silent) toast = electricityError
            } finally {
                electricityLoading = false
            }
        }
    }

    fun loadProjects(force: Boolean = false) {
        if (projects.isNotEmpty() && !force) return
        viewModelScope.launch {
            bindError = ""
            try {
                projects = electricity.searchProjects()
                if (projects.isEmpty()) bindError = "电费系统未返回可选项目"
            } catch (e: Exception) {
                bindError = e.message ?: "项目加载失败"
            }
        }
    }

    fun searchRooms(projectId: String, roomNo: String) {
        viewModelScope.launch {
            roomSearching = true
            bindError = ""
            rooms = emptyList()
            try {
                rooms = electricity.searchRooms(roomNo, projectId)
                if (rooms.isEmpty()) bindError = "没有找到匹配的宿舍，请核对楼栋和房间号"
            } catch (e: Exception) {
                bindError = e.message ?: "宿舍搜索失败"
            } finally {
                roomSearching = false
            }
        }
    }

    fun bindRoom(room: ElectricityRoom) {
        if (bindingInProgress) return
        viewModelScope.launch {
            bindingInProgress = true
            bindError = ""
            try {
                val token = electricity.createRoomToken(room)
                val parsed = electricity.loadMeters(token)
                val b = ElectricityBinding(
                    token = token, projectId = room.projectId, projectName = room.projectName,
                    roomId = room.id, roomNo = room.roomNo, topName = room.topName,
                )
                store.binding = b
                binding = b
                meters = parsed
                bindingInvalid = false
                electricityError = ""
                toast = "宿舍绑定成功"
            } catch (e: Exception) {
                bindError = e.message ?: "绑定宿舍失败"
            } finally {
                bindingInProgress = false
            }
        }
    }

    fun clearBinding() {
        store.binding = null
        binding = null
        meters = emptyList()
        bindingInvalid = false
        electricityError = ""
    }

    fun checkUpdate() {
        if (checkingUpdate) return
        viewModelScope.launch {
            checkingUpdate = true
            updateMessage = ""
            val result = withContext(Dispatchers.IO) {
                runCatching {
                    val client = OkHttpClient.Builder().connectTimeout(10, TimeUnit.SECONDS).readTimeout(15, TimeUnit.SECONDS).build()
                    val req = Request.Builder().url("https://cdn.jsdelivr.net/gh/Dremous/yanli-campus-app@cdn/latest.json").build()
                    client.newCall(req).execute().use { res ->
                        if (!res.isSuccessful) return@runCatching "检查更新失败（HTTP ${res.code}）"
                        val text = res.body?.string().orEmpty()
                        val json = JSONObject(text)
                        val latest = json.optString("version").ifBlank { json.optString("tag_name").removePrefix("v") }
                        if (latest.isBlank()) "检查更新失败：清单格式异常"
                        else if (compareVersion(latest, APP_VERSION) > 0) "发现新版本 v$latest，可在 GitHub Releases 下载"
                        else "当前已是最新版本 v$APP_VERSION"
                    }
                }.getOrDefault("检查更新失败，请稍后重试")
            }
            updateMessage = result
            checkingUpdate = false
        }
    }

    private fun weekOfTermOrZero(start: String): Int {
        val date = parseDate(start) ?: return 0
        return weekOfTerm(date)
    }

    private fun weekOfTerm(start: LocalDate): Int {
        val days = java.time.temporal.ChronoUnit.DAYS.between(start, LocalDate.now())
        return (days / 7 + 1).toInt().coerceIn(0, 30)
    }

    private fun earnedCredits(records: List<GradeRecord>): Double = records.filter { it.passed }.sumOf { it.credits }

    private fun compareVersion(a: String, b: String): Int {
        val pa = a.split(".", "-").mapNotNull { it.toIntOrNull() }
        val pb = b.split(".", "-").mapNotNull { it.toIntOrNull() }
        for (i in 0 until maxOf(pa.size, pb.size)) {
            val x = pa.getOrElse(i) { 0 }
            val y = pb.getOrElse(i) { 0 }
            if (x != y) return x.compareTo(y)
        }
        return 0
    }

    companion object {
        const val APP_VERSION = "1.6.0"
    }
}
