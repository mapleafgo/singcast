package cn.mapleafgo.singcast

import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class VpnSessionGenerationTest {
    @Test
    fun `并发取消先完成时旧会话不能发布授权`() {
        val session = VpnSessionGeneration()
        val previous = checkNotNull(session.advance { true })
        val cancelling = CountDownLatch(1)
        val finishCancel = CountDownLatch(1)
        val executor = Executors.newFixedThreadPool(2)
        try {
            val stop = executor.submit<Long?> {
                session.advance {
                    cancelling.countDown()
                    check(finishCancel.await(2, TimeUnit.SECONDS))
                    true
                }
            }
            assertTrue(cancelling.await(2, TimeUnit.SECONDS))
            val attempting = CountDownLatch(1)
            val publish = executor.submit<Boolean?> {
                attempting.countDown()
                session.ifCurrent(previous) { true }
            }
            assertTrue(attempting.await(2, TimeUnit.SECONDS))
            finishCancel.countDown()
            assertEquals(previous + 1, stop.get(2, TimeUnit.SECONDS))
            assertNull(publish.get(2, TimeUnit.SECONDS))
        } finally {
            finishCancel.countDown()
            executor.shutdownNow()
        }
    }

    @Test
    fun `有效会话可发布授权且重复停止不推进代次`() {
        val session = VpnSessionGeneration()
        val current = checkNotNull(session.advance { true })
        assertEquals("authorized", session.ifCurrent(current) { "authorized" })
        assertNull(session.advance { false })
        assertEquals(current, session.current())
    }
}
