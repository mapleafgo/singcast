package cn.mapleafgo.singcast

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class TileConfigReaderTest {
    @Test
    fun `旧配置关闭分应用且显式空策略报错`() {
        assertEquals(PerAppProxyMode.disabled, TileConfigReader.parsePolicy("{}").mode)
        org.junit.Assert.assertThrows(IllegalArgumentException::class.java) {
            TileConfigReader.parsePolicy("""{"perAppProxy":null}""")
        }
    }

    @Test
    fun `仅接管规则替换受管入站的排除规则`() {
        val policy = PerAppProxyPolicy(PerAppProxyMode.include, listOf("example.app"))
        val config = PerAppTunConfig.create(
            """{"inbounds":[{"type":"tun","tag":"tun-in","exclude_package":["old.app"]}]}""",
            policy, setOf("example.app"),
        )
        val tun = org.json.JSONObject(config.content).getJSONArray("inbounds").getJSONObject(0)
        assertEquals("example.app", tun.getJSONArray("include_package").getString(0))
        assertFalse(tun.has("exclude_package"))
        assertTrue(tun.getBoolean("auto_route"))
    }

    @Test
    fun `两端共用的策略样例区分旧配置与损坏值`() {
        val source = checkNotNull(javaClass.getResource("/per-app-proxy-settings.json")).readText()
        val fixtures = org.json.JSONObject(source)
        for (key in fixtures.keys()) {
            val settings = fixtures.getJSONObject(key).toString()
            when (key) {
                "legacy" -> assertEquals(PerAppProxyMode.disabled, TileConfigReader.parsePolicy(settings).mode)
                "valid" -> assertEquals(listOf("example.app"), TileConfigReader.parsePolicy(settings).packageNames)
                else -> org.junit.Assert.assertThrows(IllegalArgumentException::class.java) {
                    TileConfigReader.parsePolicy(settings)
                }
            }
        }
    }

    @Test
    fun `有效接管名单为空时阻止启动而空排除名单省略字段`() {
        val input = """{"inbounds":[{"type":"tun","tag":"tun-in","include_package":["old.app"]}]}"""
        val include = PerAppProxyPolicy(PerAppProxyMode.include, listOf("removed.app"))
        org.junit.Assert.assertThrows(IllegalArgumentException::class.java) {
            PerAppTunConfig.create(input, include, emptySet())
        }
        val exclude = include.copy(mode = PerAppProxyMode.exclude)
        val result = PerAppTunConfig.create(input, exclude, emptySet())
        val tun = org.json.JSONObject(result.content).getJSONArray("inbounds").getJSONObject(0)
        assertFalse(tun.has("include_package"))
        assertFalse(tun.has("exclude_package"))
    }

    private val mergedWithoutDns = """{"inbounds":[]}"""
    private val mergedIpv6 = """{"dns":{"strategy":"prefer_ipv6"}}"""
    private val mergedIpv4 = """{"dns":{"strategy":"ipv4_only"}}"""

    @Test
    fun noConfig_returnsBlankContent() {
        val cfg = TileConfigReader.parse(null, null)
        assertNull(cfg.configContent)
        assertFalse(cfg.ipv6)
        assertEquals("https://gh-proxy.org", cfg.ruleSetProxy)
    }

    @Test
    fun mergedContent_returnedAsIs() {
        val cfg = TileConfigReader.parse(mergedWithoutDns, null)
        assertEquals(mergedWithoutDns, cfg.configContent)
    }

    @Test
    fun preferIpv6_mapsTrue() {
        val cfg = TileConfigReader.parse(mergedIpv6, null)
        assertTrue(cfg.ipv6)
    }

    @Test
    fun ipv4Only_mapsFalse() {
        val cfg = TileConfigReader.parse(mergedIpv4, null)
        assertFalse(cfg.ipv6)
    }

    @Test
    fun missingDns_mapsFalse() {
        val cfg = TileConfigReader.parse(mergedWithoutDns, null)
        assertFalse(cfg.ipv6)
    }

    @Test
    fun ruleSetProxy_readFromSettings() {
        val cfg = TileConfigReader.parse(null, """{"rule-set-proxy":"https://example.com"}""")
        assertEquals("https://example.com", cfg.ruleSetProxy)
    }

    @Test
    fun missingRuleSetProxy_fallsBackToDefault() {
        val cfg = TileConfigReader.parse(null, """{"sub-ua":"x"}""")
        assertEquals("https://gh-proxy.org", cfg.ruleSetProxy)
    }

    @Test
    fun nullOrEmpty_hasNoTunInbound() {
        assertFalse(TileConfigReader.hasTunInbound(null))
        assertFalse(TileConfigReader.hasTunInbound(""))
    }

    @Test
    fun noTunInbound_returnsFalse() {
        assertFalse(TileConfigReader.hasTunInbound(mergedWithoutDns))
    }

    @Test
    fun tunInbound_returnsTrue() {
        assertTrue(TileConfigReader.hasTunInbound("""{"inbounds":[{"type":"tun"}]}"""))
    }

    @Test
    fun invalidJson_returnsFalse() {
        assertFalse(TileConfigReader.hasTunInbound("""{not json"""))
    }

    @Test
    fun canConnectVpn_noOrTunlessConfig_returnsFalse() {
        assertFalse(TileConfigReader.canConnectVpn(TileConfigReader.parse(null, null)))
        assertFalse(TileConfigReader.canConnectVpn(TileConfigReader.parse(mergedWithoutDns, null)))
    }

    @Test
    fun canConnectVpn_tunConfig_returnsTrue() {
        val cfg = TileConfigReader.parse("""{"inbounds":[{"type":"tun"}]}""", null)
        assertTrue(TileConfigReader.canConnectVpn(cfg))
    }
}
