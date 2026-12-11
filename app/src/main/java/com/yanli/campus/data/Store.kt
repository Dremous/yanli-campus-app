package com.yanli.campus.data

import android.content.Context
import android.content.SharedPreferences
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey
import kotlinx.serialization.KSerializer
import kotlinx.serialization.builtins.MapSerializer
import kotlinx.serialization.builtins.serializer
import kotlinx.serialization.json.Json

class Store(context: Context) {
    private val json = Json { ignoreUnknownKeys = true; encodeDefaults = true }
    private val prefs: SharedPreferences

    init {
        val masterKey = MasterKey.Builder(context)
            .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
            .build()
        prefs = EncryptedSharedPreferences.create(
            context,
            "yanli_campus_secure",
            masterKey,
            EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
            EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM,
        )
    }

    var cookies: Map<String, String>
        get() = read("cookies", MapSerializer(String.serializer(), String.serializer())) ?: emptyMap()
        set(value) = write("cookies", MapSerializer(String.serializer(), String.serializer()), value)

    var profile: Profile?
        get() = read("profile", Profile.serializer())
        set(value) = write("profile", Profile.serializer(), value)

    var schedule: ScheduleData?
        get() = read("schedule", ScheduleData.serializer())
        set(value) = write("schedule", ScheduleData.serializer(), value)

    var calendar: CalendarData?
        get() = read("calendar", CalendarData.serializer())
        set(value) = write("calendar", CalendarData.serializer(), value)

    var grades: GradeData?
        get() = read("grades", GradeData.serializer())
        set(value) = write("grades", GradeData.serializer(), value)

    var plan: PlanRequirement?
        get() = read("plan", PlanRequirement.serializer())
        set(value) = write("plan", PlanRequirement.serializer(), value)

    var binding: ElectricityBinding?
        get() = read("electricity_binding", ElectricityBinding.serializer())
        set(value) = write("electricity_binding", ElectricityBinding.serializer(), value)

    var termStart: String
        get() = prefs.getString("term_start", "") ?: ""
        set(value) = prefs.edit().putString("term_start", value).apply()

    var themeMode: String
        get() = prefs.getString("theme_mode", "system") ?: "system"
        set(value) = prefs.edit().putString("theme_mode", value).apply()

    var autoLogin: Boolean
        get() = prefs.getBoolean("auto_login", true)
        set(value) = prefs.edit().putBoolean("auto_login", value).apply()

    var lastUsername: String
        get() = prefs.getString("last_username", "") ?: ""
        set(value) = prefs.edit().putString("last_username", value).apply()

    fun clearCache() {
        prefs.edit().remove("schedule").remove("calendar").remove("grades").remove("plan").apply()
    }

    fun clearUserData() {
        val auto = autoLogin
        val theme = themeMode
        val term = termStart
        prefs.edit().clear().apply()
        autoLogin = auto
        themeMode = theme
        termStart = term
    }

    private fun <T> read(key: String, serializer: KSerializer<T>): T? {
        val raw = prefs.getString(key, null) ?: return null
        return runCatching { json.decodeFromString(serializer, raw) }.getOrNull()
    }

    private fun <T> write(key: String, serializer: KSerializer<T>, value: T?) {
        if (value == null) prefs.edit().remove(key).apply()
        else prefs.edit().putString(key, json.encodeToString(serializer, value)).apply()
    }
}
