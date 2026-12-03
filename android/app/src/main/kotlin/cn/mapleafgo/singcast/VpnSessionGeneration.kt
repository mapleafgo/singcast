package cn.mapleafgo.singcast

import java.util.concurrent.atomic.AtomicLong

internal class VpnSessionGeneration {
    private val generation = AtomicLong()

    fun current(): Long = generation.get()

    /// 在同一临界区更新会话状态并使旧请求失效。
    @Synchronized
    fun advance(update: () -> Boolean): Long? =
        if (update()) generation.incrementAndGet() else null

    /// 仅在会话未被替换或断开时执行授权发布。
    @Synchronized
    fun <T> ifCurrent(expected: Long, publish: () -> T): T? =
        if (generation.get() == expected) publish() else null
}
