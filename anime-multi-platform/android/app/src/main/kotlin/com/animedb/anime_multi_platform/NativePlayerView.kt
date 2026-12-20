package com.animedb.anime_multi_platform

import android.content.Context
import android.graphics.Color
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.widget.FrameLayout
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/** Superficie de vídeo nativa que Flutter coloca en el árbol de widgets. */
class NativePlayerView(context: Context) : PlatformView, SurfaceHolder.Callback {
    private val container = FrameLayout(context).apply {
        setBackgroundColor(Color.BLACK)
    }
    private val surfaceView = SurfaceView(context).apply {
        holder.addCallback(this@NativePlayerView)
    }

    init {
        container.addView(
            surfaceView,
            FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            ),
        )
        if (surfaceView.holder.surface.isValid) {
            NativePlayerBridge.attachSurface(surfaceView.holder.surface)
        }
    }

    override fun surfaceCreated(holder: SurfaceHolder) {
        NativePlayerBridge.attachSurface(holder.surface)
    }

    override fun surfaceChanged(holder: SurfaceHolder, format: Int, width: Int, height: Int) {
        NativePlayerBridge.attachSurface(holder.surface)
    }

    override fun surfaceDestroyed(holder: SurfaceHolder) {
        NativePlayerBridge.detachSurface()
    }

    override fun getView(): android.view.View = container

    override fun dispose() {
        surfaceView.holder.removeCallback(this)
        NativePlayerBridge.detachSurface()
        container.removeAllViews()
    }
}
class NativePlayerViewFactory : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(
        context: Context,
        viewId: Int,
        args: Any?,
    ): PlatformView = NativePlayerView(context)
}
