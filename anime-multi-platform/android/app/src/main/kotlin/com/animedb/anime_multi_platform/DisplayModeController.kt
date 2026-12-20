package com.animedb.anime_multi_platform

import android.app.Activity
import android.os.Build
import android.view.Display
import com.animedb.anime_multi_platform.pigeon.DisplayModeHostApi
import com.animedb.anime_multi_platform.pigeon.NativeDisplayMode
import io.flutter.plugin.common.BinaryMessenger

/**
 * Cambia el modo de pantalla del televisor (resolución + frecuencia) usando
 * las APIs públicas de Android. En móviles suele ser un no-op.
 */
object DisplayModeController : DisplayModeHostApi {
    private var activity: Activity? = null
    private var messenger: BinaryMessenger? = null
    private var originalModeId: Int? = null
    private var changed = false

    fun attach(activity: Activity, binaryMessenger: BinaryMessenger) {
        detach()
        this.activity = activity
        messenger = binaryMessenger
        DisplayModeHostApi.setUp(binaryMessenger, this)
    }

    override fun supportedModes(): List<NativeDisplayMode> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return emptyList()
        }
        val display = display() ?: return emptyList()
        return display.supportedModes.map { mode ->
            NativeDisplayMode(
                id = mode.modeId.toLong(),
                width = mode.physicalWidth.toLong(),
                height = mode.physicalHeight.toLong(),
                refreshRate = mode.refreshRate.toDouble(),
            )
        }
    }

    override fun setMode(id: Long): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            return false
        }
        val current = activity ?: return false
        val display = display() ?: return false
        val mode = display.supportedModes.firstOrNull { it.modeId.toLong() == id }
            ?: return false
        if (display.mode.modeId.toLong() == id) {
            return true
        }
        return try {
            if (!changed) {
                originalModeId = display.mode.modeId
                changed = true
            }
            val attributes = current.window.attributes
            if (attributes.preferredDisplayModeId != mode.modeId) {
                attributes.preferredDisplayModeId = mode.modeId
                current.window.attributes = attributes
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    override fun restoreMode() {
        val current = activity ?: return
        if (!changed) {
            return
        }
        val modeId = originalModeId
        changed = false
        originalModeId = null
        if (modeId == null) {
            return
        }
        try {
            val attributes = current.window.attributes
            if (attributes.preferredDisplayModeId != modeId) {
                attributes.preferredDisplayModeId = modeId
                current.window.attributes = attributes
            }
        } catch (_: Exception) {
        }
    }

    private fun display(): Display? {
        val current = activity ?: return null
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            current.display
        } else {
            @Suppress("DEPRECATION")
            current.windowManager.defaultDisplay
        }
    }

    fun detach() {
        restoreMode()
        DisplayModeHostApi.setUp(messenger ?: return, null)
        messenger = null
        activity = null
    }
}
