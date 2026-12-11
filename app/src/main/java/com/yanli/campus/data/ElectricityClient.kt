package com.yanli.campus.data

import android.util.Base64
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import okhttp3.MediaType.Companion.toMediaType
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.RequestBody.Companion.toRequestBody
import org.json.JSONArray
import org.json.JSONObject
import java.net.URLEncoder
import java.util.UUID
import java.util.concurrent.TimeUnit
import javax.crypto.Cipher
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

const val ELECTRICITY_BASE = "https://ytlg.yitsd.edu.cn/basic/prepayment"
const val ELECTRICITY_OFFICIAL = "https://ytlg.yitsd.edu.cn/pay/#/"
private const val ELECTRICITY_UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/122.0.0.0 Safari/537.36"
private val JSON_MEDIA = "application/json; charset=utf-8".toMediaType()

class ElectricityException(val code: String, message: String, val statusCode: Int? = null) : Exception(message) {
    val sessionInvalid: Boolean
        get() = statusCode == 401 || code == "401" || message.orEmpty().contains("登录") || message.orEmpty().contains("认证失败") || message.orEmpty().contains("令牌")
}

class ElectricityClient {
    private val http = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(25, TimeUnit.SECONDS)
        .followRedirects(false)
        .build()

    suspend fun searchProjects(): List<ElectricityProject> = withContext(Dispatchers.IO) {
        parseProjects(request("/app/searchAllProject", JSONObject().toString()).opt("data"))
    }

    suspend fun searchRooms(roomNo: String, projectId: String): List<ElectricityRoom> = withContext(Dispatchers.IO) {
        if (roomNo.isBlank()) return@withContext emptyList()
        val body = JSONObject().put("roomNo", roomNo.trim()).put("projectId", projectId).toString()
        parseRooms(request("/app/searchAllRoomNo", body).opt("data"))
    }

    suspend fun createRoomToken(room: ElectricityRoom): String = withContext(Dispatchers.IO) {
        if (room.remark.isBlank()) throw ElectricityException("EMPTY_REMARK", "该宿舍缺少绑定信息，请换一个房间或联系宿管")
        val body = JSONObject().put("param", room.remark).toString()
        val data = request("/app/saveToken", body).opt("data")
        val token = when (data) {
            null -> ""
            is String -> data.trim()
            is JSONObject -> data.optString("token").trim()
            else -> data?.toString()?.trim().orEmpty()
        }
        if (token.isBlank()) throw ElectricityException("EMPTY_TOKEN", "未能获取房间令牌，请稍后重试或重新选择宿舍")
        token
    }

    suspend fun loadMeters(token: String): List<ElectricityMeter> = withContext(Dispatchers.IO) {
        parseMeters(request("/app/MainInfoSushe", null, "GET", token).opt("data"))
    }

    fun rechargeUrl(meter: ElectricityMeter): String {
        val base = "$ELECTRICITY_OFFICIAL?roomNo=${url(meter.roomNo)}&meterId=${url(meter.meterId)}"
        return base
    }

    private fun request(path: String, body: String?, method: String = "POST", token: String? = null): JSONObject {
        val builder = Request.Builder()
            .url(ELECTRICITY_BASE + path)
            .header("User-Agent", ELECTRICITY_UA)
            .header("Accept", "application/json")
            .header("Origin", "https://ytlg.yitsd.edu.cn")
            .header("Referer", "https://ytlg.yitsd.edu.cn/pay/")
            .header("Csrftoken", csrfToken())
        if (!token.isNullOrBlank()) builder.header("token", token)
        if (body != null) builder.post(body.toRequestBody(JSON_MEDIA))
        else if (method == "POST") builder.post("{}".toRequestBody(JSON_MEDIA))
        else builder.get()
        val response = try {
            http.newCall(builder.build()).execute()
        } catch (e: Exception) {
            throw ElectricityException("NETWORK", "无法连接电费系统：${e.message ?: "网络异常"}")
        }
        response.use { res ->
            val text = res.body?.string().orEmpty()
            val obj = runCatching { JSONObject(text) }.getOrNull()
            if (!res.isSuccessful) {
                throw ElectricityException(
                    obj?.optString("errorCode").orEmpty().ifBlank { "HTTP_${res.code}" },
                    obj?.optString("errorMsg").orEmpty().ifBlank { httpMessage(res.code) },
                    res.code,
                )
            }
            if (obj == null) throw ElectricityException("BAD_RESPONSE", "电费系统返回格式异常")
            val success = obj.optString("success").trim()
            if (success != "1") {
                throw ElectricityException(
                    obj.optString("errorCode").orEmpty().ifBlank { "REQUEST_FAILED" },
                    obj.optString("errorMsg").orEmpty().ifBlank { "电费系统请求失败" },
                )
            }
            return obj
        }
    }

    private fun httpMessage(code: Int): String = when (code) {
        401 -> "登录已过期，请重新绑定宿舍"
        403 -> "没有权限访问该电费数据"
        404 -> "电费接口不存在"
        else -> "电费系统请求失败（HTTP $code）"
    }

    private fun csrfToken(): String {
        val uuid = UUID.randomUUID().toString()
        val plain = "acrel$uuid:${System.currentTimeMillis()}".toByteArray(Charsets.UTF_8)
        val size = ((plain.size + 15) / 16) * 16
        val padded = ByteArray(size).also { plain.copyInto(it) }
        val key = "1234567890123456".toByteArray(Charsets.UTF_8)
        val cipher = Cipher.getInstance("AES/CBC/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, SecretKeySpec(key, "AES"), IvParameterSpec(key))
        return Base64.encodeToString(cipher.doFinal(padded), Base64.NO_WRAP)
    }

    private fun JSONObject.opt(key: String): Any? = if (isNull(key)) null else get(key)

    private fun parseProjects(data: Any?): List<ElectricityProject> {
        val list = data as? JSONArray ?: return emptyList()
        return (0 until list.length()).mapNotNull { i ->
            val o = list.optJSONObject(i) ?: return@mapNotNull null
            val id = o.optString("id").trim()
            if (id.isBlank()) null else ElectricityProject(id, o.optString("projectName").trim())
        }
    }

    private fun parseRooms(data: Any?): List<ElectricityRoom> {
        val list = data as? JSONArray ?: return emptyList()
        return (0 until list.length()).mapNotNull { i ->
            val o = list.optJSONObject(i) ?: return@mapNotNull null
            val id = o.optString("id").trim()
            val no = o.optString("roomNo").trim()
            if (id.isBlank() || no.isBlank()) null else ElectricityRoom(
                id = id, roomNo = no, projectId = o.optString("projectId").trim(),
                projectName = o.optString("projectName").trim(), topName = o.optString("topName").trim(),
                account = o.optString("account").trim(), remark = o.optString("remark").trim(),
            )
        }
    }

    private fun parseMeters(data: Any?): List<ElectricityMeter> {
        val list = data as? JSONArray ?: return emptyList()
        return (0 until list.length()).mapNotNull { i ->
            val o = list.optJSONObject(i) ?: return@mapNotNull null
            val meterId = o.optString("meterID").trim()
            if (meterId.isBlank()) return@mapNotNull null
            val circuitsRaw = o.opt("circuitContent")
            val circuits = mutableListOf<String>()
            val array = when (circuitsRaw) {
                null -> null
                is JSONArray -> circuitsRaw
                is String -> runCatching { JSONArray(circuitsRaw) }.getOrNull()
                else -> null
            }
            if (array != null) for (j in 0 until array.length()) {
                val item = array.opt(j)
                if (item is JSONObject) item.keys().forEach { k -> item.optString(k).trim().takeIf { it.isNotBlank() }?.let(circuits::add) }
                else item?.toString()?.trim()?.takeIf { it.isNotBlank() }?.let(circuits::add)
            }
            ElectricityMeter(
                meterId = meterId, roomId = o.optString("roomID").trim(), roomNo = o.optString("roomNo").trim(),
                meterType = o.optString("meterType").trim(), meterSn = o.optString("meterSN").trim(),
                balance = o.optString("money").toDoubleOrNull() ?: o.optDouble("money", 0.0),
                dayUse = o.optString("dayUse").toDoubleOrNull() ?: o.optDouble("dayUse", 0.0),
                unit = o.optString("unit").trim().ifBlank { "kW·h" }, circuits = circuits.distinct(),
                feeType = o.optString("feeType").toIntOrNull() ?: 0,
                offline = o.optString("unConnect").equals("true", true),
                openOrClose = o.optString("openOrClose").equals("true", true),
            )
        }
    }

    private fun url(text: String): String = URLEncoder.encode(text, "UTF-8")
}
