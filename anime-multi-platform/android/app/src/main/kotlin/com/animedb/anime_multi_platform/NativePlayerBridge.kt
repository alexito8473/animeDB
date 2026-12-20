package com.animedb.anime_multi_platform

import android.app.Activity
import android.media.MediaCodecList
import android.media.MediaFormat
import android.os.Build
import android.util.Log
import android.view.Surface
import com.animedb.anime_multi_platform.pigeon.NativePlayerEngineType
import com.animedb.anime_multi_platform.pigeon.NativePlayerEvent
import com.animedb.anime_multi_platform.pigeon.NativePlayerHostApi
import com.animedb.anime_multi_platform.pigeon.NativePlayerOpenRequest
import com.animedb.anime_multi_platform.pigeon.NativePlayerStats
import com.animedb.anime_multi_platform.pigeon.NativeVideoDecoderInfo
import com.animedb.anime_multi_platform.pigeon.PigeonEventSink
import com.animedb.anime_multi_platform.pigeon.StreamPlayerEventsEventChannel
import com.animedb.anime_multi_platform.pigeon.StreamPlayerEventsStreamHandler
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.view.TextureRegistry

/**
 * Implementación de los canales Pigeon del reproductor.
 *
 * Mantiene una instancia de cada motor (ExoPlayer y MediaPlayer) y activa el
 * que pide Flutter en cada `open`. Así el cambio de motor desde Ajustes se
 * aplica en la siguiente reproducción sin reinstalar la app.
 *
 * La salida de vídeo usa una textura de Flutter (`SurfaceProducer`) en lugar
 * de un `PlatformView`. Esto evita la capa extra del display virtual y permite
 * que ExoPlayer escriba directamente en la textura que compone Impeller.
 */
object NativePlayerBridge : NativePlayerHostApi {

    private var activity: Activity? = null
    private var messenger: BinaryMessenger? = null
    private var textureRegistry: TextureRegistry? = null
    private var eventChannel: StreamPlayerEventsEventChannel? = null

    private var mediaPlayerEngine: NativePlayerController? = null
    private var exoPlayerEngine: ExoPlayerNativeController? = null
    private var activeEngine: NativePlayerEngine? = null
    private var eventSink: PigeonEventSink<NativePlayerEvent>? = null
    private var currentSurface: Surface? = null
    private var surfaceProducer: TextureRegistry.SurfaceProducer? = null
    private var requestedEngine: NativePlayerEngineType? = null

    private val streamHandler = object : StreamPlayerEventsStreamHandler() {
        override fun onListen(
            p0: Any?,
            sink: PigeonEventSink<NativePlayerEvent>,
        ) {
            eventSink = sink
            activeEngine?.eventSink = sink
        }

        override fun onCancel(p0: Any?) {
            eventSink = null
            activeEngine?.eventSink = null
        }
    }

    fun attach(
        activity: Activity,
        binaryMessenger: BinaryMessenger,
        textures: TextureRegistry,
    ) {
        detach()
        this.activity = activity
        messenger = binaryMessenger
        textureRegistry = textures
        NativePlayerHostApi.setUp(binaryMessenger, this)
        eventChannel = StreamPlayerEventsStreamHandler.register(
            binaryMessenger,
            streamHandler,
        )
    }

    override fun open(request: NativePlayerOpenRequest) {
        val currentActivity = activity ?: return
        requestedEngine = request.engine
        Log.i(
            TAG,
            "open engine=${request.engine} decoder=${request.decoderName} " +
                "buffer=${request.bufferSeconds}s",
        )

        val target = when (request.engine) {
            NativePlayerEngineType.EXO_PLAYER -> exoPlayerEngine
                ?: ExoPlayerNativeController(currentActivity).also {
                    exoPlayerEngine = it
                }

            NativePlayerEngineType.MEDIA_PLAYER -> mediaPlayerEngine
                ?: NativePlayerController(currentActivity).also {
                    mediaPlayerEngine = it
                }
        }

        if (activeEngine !== target) {
            activeEngine?.release()
            activeEngine?.eventSink = null
            activeEngine = target
            target.eventSink = eventSink
            currentSurface?.let { target.attachSurface(it) }
        } else {
            target.eventSink = eventSink
        }
        target.open(request)
    }

    override fun play() {
        activeEngine?.play()
    }

    override fun pause() {
        activeEngine?.pause()
    }

    override fun seekTo(positionMs: Long) {
        activeEngine?.seekTo(positionMs)
    }

    override fun setVolume(volume: Double) {
        activeEngine?.setVolume(volume)
    }

    override fun setRate(rate: Double) {
        activeEngine?.setRate(rate)
    }

    override fun selectAudioTrack(id: String) {
        activeEngine?.selectAudioTrack(id)
    }

    override fun selectSubtitleTrack(id: String?) {
        activeEngine?.selectSubtitleTrack(id)
    }

    override fun getStats(): NativePlayerStats {
        val base = activeEngine?.getStats() ?: NativePlayerStats(
            width = 0L,
            height = 0L,
            bufferedPercent = 0.0,
            decoder = "Sin reproducción",
            renderer = "Textura Flutter",
        )
        return base.copy(
            requestedEngine = engineLabel(requestedEngine),
            activeEngine = engineLabel(activeEngine),
        )
    }

    override fun listVideoDecoders(): List<NativeVideoDecoderInfo> {
        val result = mutableListOf<NativeVideoDecoderInfo>()
        try {
            val codecList = MediaCodecList(MediaCodecList.ALL_CODECS)
            for (info in codecList.codecInfos) {
                if (info.isEncoder) continue
                val videoTypes = info.supportedTypes.filter {
                    it.startsWith("video/")
                }
                if (videoTypes.isEmpty()) continue
                if (!videoTypes.contains(MediaFormat.MIMETYPE_VIDEO_AVC) &&
                    !videoTypes.contains(MediaFormat.MIMETYPE_VIDEO_HEVC)
                ) {
                    continue
                }
                val hardware = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    info.isHardwareAccelerated
                } else {
                    !info.name.contains("google", ignoreCase = true) &&
                        !info.name.contains("sw.", ignoreCase = true)
                }
                val software = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    info.isSoftwareOnly
                } else {
                    info.name.contains("google", ignoreCase = true) ||
                        info.name.contains("sw.", ignoreCase = true)
                }
                val alias = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    info.isAlias
                } else {
                    false
                }
                result.add(
                    NativeVideoDecoderInfo(
                        name = info.name,
                        hardwareAccelerated = hardware,
                        softwareOnly = software,
                        alias = alias,
                        supportedTypes = videoTypes,
                    )
                )
            }
        } catch (error: Throwable) {
            // Un firmware roto no debe impedir abrir Ajustes.
        }
        return result.sortedWith(
            compareByDescending<NativeVideoDecoderInfo> {
                it.hardwareAccelerated
            }
                .thenBy { it.alias }
                .thenBy { it.name }
        )
    }

    override fun createVideoTexture(): Long {
        val registry = textureRegistry ?: return -1L
        releaseVideoTexture()
        return try {
            val producer = registry.createSurfaceProducer()
            surfaceProducer = producer
            Log.i(TAG, "textura creada id=${producer.id()}")
            producer.setCallback(
                object : TextureRegistry.SurfaceProducer.Callback {
                    override fun onSurfaceAvailable() {
                        val current = surfaceProducer ?: return
                        val surface = current.surface
                        if (surface != null && surface.isValid) {
                            currentSurface = surface
                            activeEngine?.attachSurface(surface)
                        }
                    }

                    override fun onSurfaceCleanup() {
                        if (surfaceProducer === producer) {
                            currentSurface = null
                            activeEngine?.detachSurface()
                        }
                    }
                }
            )
            val surface = producer.surface
            if (surface != null && surface.isValid) {
                currentSurface = surface
                activeEngine?.attachSurface(surface)
            }
            producer.id()
        } catch (_: Throwable) {
            surfaceProducer?.release()
            surfaceProducer = null
            -1L
        }
    }

    override fun releaseVideoTexture() {
        val producer = surfaceProducer
        surfaceProducer = null
        currentSurface = null
        try {
            activeEngine?.detachSurface()
        } catch (_: Throwable) {
        }
        try {
            producer?.release()
        } catch (_: Throwable) {
        }
    }

    override fun release() {
        activeEngine?.release()
    }

    fun attachSurface(surface: Surface) {
        currentSurface = surface
        activeEngine?.attachSurface(surface)
    }

    fun detachSurface() {
        currentSurface = null
        activeEngine?.detachSurface()
    }

    fun detach() {
        activeEngine?.release()
        mediaPlayerEngine?.release()
        exoPlayerEngine?.release()
        activeEngine = null
        mediaPlayerEngine = null
        exoPlayerEngine = null
        releaseVideoTexture()
        currentSurface = null
        eventSink = null
        requestedEngine = null
        eventChannel?.setStreamHandler(null)
        eventChannel = null
        messenger?.let { NativePlayerHostApi.setUp(it, null) }
        messenger = null
        textureRegistry = null
        activity = null
    }

    private fun engineLabel(engine: NativePlayerEngine?): String? {
        return when (engine) {
            is ExoPlayerNativeController -> "ExoPlayer"
            is NativePlayerController -> "MediaPlayer"
            else -> null
        }
    }

    private fun engineLabel(type: NativePlayerEngineType?): String? {
        return when (type) {
            NativePlayerEngineType.EXO_PLAYER -> "ExoPlayer"
            NativePlayerEngineType.MEDIA_PLAYER -> "MediaPlayer"
            else -> null
        }
    }

    private const val TAG = "AnimeDBPlayer"
}
