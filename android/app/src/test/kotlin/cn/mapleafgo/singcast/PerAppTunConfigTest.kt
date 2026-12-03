package cn.mapleafgo.singcast

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Test

class PerAppTunConfigTest {
    private val source = """{"inbounds":[{"type":"tun","tag":"tun-in","include_package":["old.app"]}]}"""
    private val exclude = PerAppProxyPolicy(PerAppProxyMode.exclude, listOf("example.app"))

    @Test
    fun `受管入站缺失或重复时拒绝生成配置`() {
        for (inbounds in listOf(
            "[]",
            """[{"type":"tun","tag":"tun-in"},{"type":"tun","tag":"tun-in"}]""",
        )) {
            assertThrows(IllegalArgumentException::class.java) {
                PerAppTunConfig.create("""{"inbounds":$inbounds}""", exclude, setOf("example.app"))
            }
        }
    }

    @Test
    fun `排除策略覆盖原接管字段而关闭策略清除名单字段`() {
        fun inbound(policy: PerAppProxyPolicy) = JSONObject(
            PerAppTunConfig.create(source, policy, setOf("example.app")).content,
        ).getJSONArray("inbounds").getJSONObject(0)

        val excluded = inbound(exclude)
        assertFalse(excluded.has("include_package"))
        assertEquals("example.app", excluded.getJSONArray("exclude_package").getString(0))
        val disabled = inbound(PerAppProxyPolicy.disabled)
        assertFalse(disabled.has("include_package"))
        assertFalse(disabled.has("exclude_package"))
    }
}
