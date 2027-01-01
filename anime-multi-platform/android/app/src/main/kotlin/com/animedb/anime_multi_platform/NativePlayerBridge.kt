package com.animedb.anime_multi_platform

import android.app.Activity
import android.media.MediaCodecList
import android.media.MediaFormat
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Surface
import com.animedb.anime_multi_platform.pigeon.NativePlayerEngineType
import com.animedb.anime_multi_platform.pigeon.NativePlayerEvent
import com.animedb.anime_multi_platform.pigeon.NativePlayerEventType
import com.animedb.anime_multi_platform.pigeon.NativePlayerHostApi
import com.animedb.anime_multi_platform.pigeon.NativePlayerOpenRequest
import com.animedb.anime_multi_platform.pigeon.NativePlayerStats
import com.animedb.anime_multi_platform.pigeon.NativeVideoDecoderInfo
import com.animedb.anime_multi_platform.pigeon.NativeVideoOutput
import com.animedb.anime_multi_platform.pigeon.PigeonEventSink
import com.animedb.anime_multi_platform.pigeon.StreamPlayerEventsEventChannel
import com.animedb.anime_multi_platform.pigeon.StreamPlayerEventsStreamHandler
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.view.TextureRegistry
import java.util.Locale

/**
 * Implementación de los canales Pigeon del reproductor.
 *
 * Mantiene una instancia de cada motor (ExoPlayer y MediaPlayer) y activa el
 * que pide Flutter en cada `open`. Así el cambio de motor desde Ajustes se
 * aplica en la siguiente reproducción sin reinstalar la app.
 *
 * La salida de vídeo puede usar una vista nativa (`SurfaceView` dentro de un
 * `PlatformView`) o una textura de Flutter (`SurfaceProducer`). Si la vista
 * nativa no entrega una superficie a tiempo, se avisa a Flutter para cambiar
 * a la textura sin reiniciar la reproducción.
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
    private var textureSurface: Surface? = null
    private var nativeSurface: Surface? = null
    private var surfaceProducer: TextureRegistry.SurfaceProducer? = null
    private var requestedEngine: NativePlayerEngineType? = null
    private var requestedOutput: NativeVideoOutput? = null

    private val mainHandler = Handler(Looper.getMainLooper())
    private var surfaceFallbackRunnable: Runnable? = null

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
        cancelSurfaceFallback()
        requestedEngine = request.engine
        requestedOutput = request.output

        // Se respeta literalmente el decodificador manual elegido en Ajustes,
        // incluido c2.android.*, y no se limpia el historial de fallos aquí:
        // solo la selección automática consulta DecoderFailureStore.
        val normalizedDecoder = request.decoderName
            ?.trim()
            ?.takeIf { it.isNotEmpty() }
        val effectiveRequest = if (normalizedDecoder != request.decoderName) {
            request.copy(decoderName = normalizedDecoder)
        } else {
            request
        }

        Log.i(
            TAG,
            "open engine=${effectiveRequest.engine} output=${effectiveRequest.output} " +
                    "decoder=${effectiveRequest.decoderName} " +
                    "buffer=${effectiveRequest.bufferSeconds}s",
        )

        val target = when (effectiveRequest.engine) {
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
        } else {
            target.eventSink = eventSink
        }

        // Cada motor recibe únicamente la superficie correspondiente al tipo
        // de salida solicitado. Si aún no existe, se adjuntará en cuanto llegue.
        val desiredSurface = when (effectiveRequest.output) {
            NativeVideoOutput.NATIVE_SURFACE -> nativeSurface?.takeIf { it.isValid }
            NativeVideoOutput.FLUTTER_TEXTURE -> textureSurface?.takeIf { it.isValid }
        }
        if (desiredSurface != null) {
            target.attachSurface(desiredSurface)
        } else {
            target.detachSurface()
        }
        target.open(effectiveRequest)
        scheduleSurfaceFallbackIfNeeded()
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
            renderer = "Sin salida",
        )
        val renderer = when {
            activeEngine == null || requestedOutput == null -> base.renderer
            activeEngine is ExoPlayerNativeController -> when (requestedOutput) {
                NativeVideoOutput.NATIVE_SURFACE -> "ExoPlayer · SurfaceView"
                NativeVideoOutput.FLUTTER_TEXTURE -> "ExoPlayer · textura Flutter"
                else -> base.renderer
            }
            activeEngine is NativePlayerController -> when (requestedOutput) {
                NativeVideoOutput.NATIVE_SURFACE -> "MediaPlayer · SurfaceView"
                NativeVideoOutput.FLUTTER_TEXTURE -> "MediaPlayer · textura Flutter"
                else -> base.renderer
            }
            else -> base.renderer
        }
        return base.copy(
            renderer = renderer,
            requestedEngine = engineLabel(requestedEngine),
            activeEngine = engineLabel(activeEngine),
        )
    }

    override fun listVideoDecoders(): List<NativeVideoDecoderInfo> {
        val result = mutableListOf<NativeVideoDecoderInfo>()
        val failedBefore = activity?.let(DecoderFailureStore::failed) ?: emptySet()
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
                val isSwName = isSoftwareDecoderName(info.name)
                val hardware = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    info.isHardwareAccelerated && !isSwName
                } else {
                    !isSwName
                }
                val software = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    info.isSoftwareOnly || isSwName
                } else {
                    isSwName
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
                        failedBefore = info.name in failedBefore,
                    )
                )
            }
        } catch (_: Throwable) {
            // Un firmware roto no debe impedir abrir Ajustes.
        }
        return result.sortedWith(
            compareByDescending<NativeVideoDecoderInfo> {
                it.hardwareAccelerated
            }
                .thenBy { it.softwareOnly }
                .thenBy { it.alias }
                .thenBy { it.name }
        )
    }

    override fun clearFailedVideoDecoders() {
        activity?.let(DecoderFailureStore::clear)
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
                        if (surfaceProducer !== producer) return
                        val current = surfaceProducer ?: return
                        val surface = current.surface
                        if (surface != null && surface.isValid) {
                            textureSurface = surface
                            if (requestedOutput == NativeVideoOutput.FLUTTER_TEXTURE) {
                                activeEngine?.attachSurface(surface)
                            }
                        }
                    }

                    override fun onSurfaceCleanup() {
                        if (surfaceProducer === producer) {
                            textureSurface = null
                            if (requestedOutput == NativeVideoOutput.FLUTTER_TEXTURE) {
                                activeEngine?.detachSurface()
                            }
                        }
                    }
                }
            )
            val surface = producer.surface
            if (surface != null && surface.isValid) {
                textureSurface = surface
                if (requestedOutput == NativeVideoOutput.FLUTTER_TEXTURE) {
                    activeEngine?.attachSurface(surface)
                }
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
        textureSurface = null
        if (requestedOutput == NativeVideoOutput.FLUTTER_TEXTURE) {
            try {
                activeEngine?.detachSurface()
            } catch (_: Throwable) {
            }
        }
        try {
            producer?.release()
        } catch (_: Throwable) {
        }
    }

    override fun release() {
        cancelSurfaceFallback()
        activeEngine?.release()
    }

    /** Superficie del `SurfaceView` nativo (`animedb/native_player_view`). */
    fun attachSurface(surface: Surface) {
        if (!surface.isValid) return
        cancelSurfaceFallback()
        nativeSurface = surface
        if (requestedOutput == NativeVideoOutput.NATIVE_SURFACE) {
            activeEngine?.attachSurface(surface)
        }
    }

    fun detachSurface() {
        cancelSurfaceFallback()
        nativeSurface = null
        if (requestedOutput == NativeVideoOutput.NATIVE_SURFACE) {
            activeEngine?.detachSurface()
        }
    }

    private fun scheduleSurfaceFallbackIfNeeded() {
        cancelSurfaceFallback()
        if (requestedOutput != NativeVideoOutput.NATIVE_SURFACE) return
        if (nativeSurface?.isValid == true) return
        if (activeEngine == null) return

        val fallback = Runnable {
            surfaceFallbackRunnable = null
            if (requestedOutput != NativeVideoOutput.NATIVE_SURFACE) {
                return@Runnable
            }
            if (nativeSurface?.isValid == true) {
                return@Runnable
            }

            val engine = activeEngine ?: return@Runnable
            // La vista nativa no llegó a crear su superficie. Se pasa a la
            // textura de Flutter y se avisa a Dart para que cambie el widget.
            requestedOutput = NativeVideoOutput.FLUTTER_TEXTURE
            val availableTexture = textureSurface?.takeIf { it.isValid }
            if (availableTexture != null) {
                engine.attachSurface(availableTexture)
            }
            Log.w(
                TAG,
                "SurfaceView sin superficie tras ${SURFACE_FALLBACK_TIMEOUT_MS}ms; " +
                        "se usa textura Flutter",
            )
            eventSink?.success(
                NativePlayerEvent(
                    type = NativePlayerEventType.INFO,
                    message = "SurfaceView sin superficie; usando textura Flutter",
                    extra = EXTRA_SURFACE_FALLBACK,
                )
            )
        }
        surfaceFallbackRunnable = fallback
        mainHandler.postDelayed(fallback, SURFACE_FALLBACK_TIMEOUT_MS)
    }

    private fun cancelSurfaceFallback() {
        surfaceFallbackRunnable?.let(mainHandler::removeCallbacks)
        surfaceFallbackRunnable = null
    }

    fun detach() {
        cancelSurfaceFallback()
        val engines = listOfNotNull(mediaPlayerEngine, exoPlayerEngine).distinct()
        for (engine in engines) {
            engine.eventSink = null
            engine.release()
        }
        activeEngine = null
        mediaPlayerEngine = null
        exoPlayerEngine = null
        releaseVideoTexture()
        textureSurface = null
        nativeSurface = null
        eventSink = null
        requestedEngine = null
        requestedOutput = null
        eventChannel?.setStreamHandler(null)
        eventChannel = null
        messenger?.let { NativePlayerHostApi.setUp(it, null) }
        messenger = null
        textureRegistry = null
        activity = null
    }

    private fun isSoftwareDecoderName(name: String): Boolean {
        val lower = name.lowercase(Locale.ROOT)
        return lower.startsWith("c2.android.") ||
                lower.startsWith("omx.google.") ||
                lower.contains(".sw.")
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
    private const val SURFACE_FALLBACK_TIMEOUT_MS = 2_000L

    /** Aviso a Flutter para cambiar de `SurfaceView` a textura. */
    private const val EXTRA_SURFACE_FALLBACK = -7002L
}