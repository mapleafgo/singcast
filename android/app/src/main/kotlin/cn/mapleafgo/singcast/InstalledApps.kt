package cn.mapleafgo.singcast

import android.content.Context
import android.content.Intent

internal object InstalledApps {
    @Suppress("DEPRECATION")
    fun list(context: Context): List<Map<String, String>> {
        val manager = context.packageManager
        val launcher = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return manager.queryIntentActivities(launcher, 0)
            .map { it.activityInfo.applicationInfo }
            .distinctBy { it.packageName }
            .sortedWith(compareBy({ it.loadLabel(manager).toString().lowercase() }, { it.packageName }))
            .map { mapOf("packageName" to it.packageName, "label" to it.loadLabel(manager).toString()) }
    }
}
