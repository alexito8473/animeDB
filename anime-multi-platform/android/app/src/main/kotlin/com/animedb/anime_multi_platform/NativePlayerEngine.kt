package com.animedb.anime_multi_platform

import android.view.Surface
import com.animedb.anime_multi_platform.pigeon.NativePlayerEvent
import com.animedb.anime_multi_platform.pigeon.NativePlayerOpenRequest
import com.animedb.anime_multi_platform.pigeon.NativePlayerStats
import com.animedb.anime_multi_platform.pigeon.PigeonEventSink

/**
 * Contrato interno común de los motores de vídeo nativos de Android.
 *
 * El puente Pigeon y la vista de vídeo hablan siempre con esta interfaz, de modo
 * que se puede cambiar entre ExoPlayer y MediaPlayer sin tocar Flutter.
 */
internal interface NativePlayerEngine {
    var eventSink: PigeonEventSink<NativePlayerEvent>?

    fun open(request: NativePlayerOpenRequest)

    fun play()

    fun pause()

    fun seekTo(positionMs: Long)

    fun setVolume(volume: Double)

    fun setRate(rate: Double)

    fun selectAudioTrack(id: String)

    fun selectSubtitleTrack(id: String?)

    fun getStats(): NativePlayerStats

    fun attachSurface(surface: Surface)

    fun detachSurface()

    fun release()
}
