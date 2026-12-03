package cn.mapleafgo.singcast

import org.json.JSONArray
import org.json.JSONObject

internal enum class PerAppProxyMode { disabled, exclude, include }

internal data class PerAppProxyPolicy(val mode: PerAppProxyMode, val packageNames: List<String>) {
    companion object {
        val disabled = PerAppProxyPolicy(PerAppProxyMode.disabled, emptyList())
        fun parse(value: Any?): PerAppProxyPolicy {
            val invalid = "PER_APP_POLICY_INVALID"
            val obj = value as? JSONObject ?: throw IllegalArgumentException(invalid)
            val mode = PerAppProxyMode.entries.firstOrNull { it.name == obj.opt("mode") }
                ?: throw IllegalArgumentException(invalid)
            val packages = obj.optJSONArray("packageNames") ?: throw IllegalArgumentException(invalid)
            val names = (0 until packages.length()).map {
                packages.opt(it) as? String ?: throw IllegalArgumentException(invalid)
            }
            return PerAppProxyPolicy(mode, names.filter { it.isNotBlank() }.distinct())
        }
    }
}

internal class PerAppTunConfig private constructor(
    val content: String,
    val mode: PerAppProxyMode,
    val packages: List<String>,
) {
    companion object {
        fun create(content: String, policy: PerAppProxyPolicy, installed: Set<String>): PerAppTunConfig {
            val root = JSONObject(content)
            val inbounds = root.getJSONArray("inbounds")
            val tun = (0 until inbounds.length()).mapNotNull { inbounds.optJSONObject(it) }
                .singleOrNull { it.optString("type") == "tun" && it.optString("tag") == "tun-in" }
                ?: throw IllegalArgumentException("PER_APP_TUN_MISSING")
            val packages = if (policy.mode == PerAppProxyMode.disabled) emptyList()
                else policy.packageNames.filter { it in installed }
            require(policy.mode != PerAppProxyMode.include || packages.isNotEmpty()) { "PER_APP_EMPTY_INCLUDE" }
            tun.remove("include_package")
            tun.remove("exclude_package")
            tun.put("auto_route", true)
            if (packages.isNotEmpty()) {
                val field = if (policy.mode == PerAppProxyMode.include) "include_package" else "exclude_package"
                tun.put(field, JSONArray(packages))
            }
            return PerAppTunConfig(root.toString(), policy.mode, packages)
        }
    }
}
