package cn.mapleafgo.singcast

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class PerAppPolicyWriteTest {
    private var now = 100L
    private var settled = 0

    private fun request() = SingcastVpnService.PolicyWrite(
        "current",
        SingcastVpnService.PolicyWriter(),
        PerAppProxyPolicy.disabled,
        clock = { now },
    ) { settled++ }

    @Test
    fun `旧请求和过期授权不能获得写入资格`() {
        val request = request()
        assertEquals(0L, request.claim("old"))
        now += 5000
        assertEquals(0L, request.claim("current"))
        request.expireUnused()
        assertEquals(false, request.saved)
        assertEquals(1, settled)
    }

    @Test
    fun `断开时取消未领取的授权并等待已领取的写入结果`() {
        val unclaimed = request()
        unclaimed.expireUnused()
        assertEquals(0L, unclaimed.claim("current"))
        assertEquals(false, unclaimed.saved)

        val claimed = request()
        assertEquals(5000L, claimed.claim("current"))
        claimed.expireUnused()
        assertNull(claimed.saved)
        claimed.complete("current", true)
        assertEquals(true, claimed.saved)
        assertEquals(2, settled)
    }

    @Test
    fun `回执只确认当前请求一次`() {
        val request = request()
        assertEquals(5000L, request.claim("current"))
        request.complete("old", true)
        assertNull(request.saved)
        request.complete("current", true)
        request.complete("current", false)
        assertEquals(true, request.saved)
        assertEquals(1, settled)
    }

    @Test
    fun `写入方退出后只能确认已经领取且实际落盘的策略`() {
        val unclaimed = request()
        unclaimed.writerDestroyed(true)
        assertEquals(false, unclaimed.saved)
        val missing = request()
        missing.claim("current")
        missing.writerDestroyed(false)
        assertEquals(false, missing.saved)
        val committed = request()
        committed.claim("current")
        committed.writerDestroyed(true)
        committed.complete("current", false)
        assertEquals(true, committed.saved)
        assertEquals(3, settled)
    }
    @Test
    fun `新启动等待写入结果，超时不把未确认策略视为已提交`() {
        val request = request()
        request.claim("current")
        assertEquals(false, request.awaitSettlement(1))
        assertNull(request.saved)
        request.complete("current", true)
        assertEquals(true, request.awaitSettlement(0))
        assertEquals(true, request.saved)
    }

}
