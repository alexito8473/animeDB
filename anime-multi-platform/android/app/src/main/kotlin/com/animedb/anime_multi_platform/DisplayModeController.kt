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

        val currentModeId = display.mode.modeId
        if (currentModeId == mode.modeId && current.window.attributes.preferredDisplayModeId == mode.modeId) {
            return true
        }

        return try {
            if (!changed) {
                originalModeId = currentModeId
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
        val targetModeId = originalModeId ?: 0
        try {
            val attributes = current.window.attributes
            if (attributes.preferredDisplayModeId != targetModeId) {
                attributes.preferredDisplayModeId = targetModeId
                current.window.attributes = attributes
            }
            changed = false
            originalModeId = null
        } catch (_: Exception) {
            // Mantenemos `changed = true` para poder reintentar si la ventana aún no está lista.
        }
    }

    private fun display(): Display? {
        val current = activity ?: return null
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            @Suppress("DEPRECATION")
            current.display ?: current.windowManager.defaultDisplay
        } else {
            @Suppress("DEPRECATION")
            current.windowManager.defaultDisplay
        }
    }

    fun detach() {
        restoreMode()
        val currentMessenger = messenger
        messenger = null
        activity = null
        if (currentMessenger != null) {
            try {
                DisplayModeHostApi.setUp(currentMessenger, null)
            } catch (_: Exception) {
            }
        }
    }
}
