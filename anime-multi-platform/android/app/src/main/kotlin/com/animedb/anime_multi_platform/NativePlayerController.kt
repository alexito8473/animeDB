package com.animedb.anime_multi_platform

import android.app.Activity
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaFormat
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.view.Surface
import android.view.WindowManager
import com.animedb.anime_multi_platform.pigeon.NativePlayerEvent
import com.animedb.anime_multi_platform.pigeon.NativePlayerEventType
import com.animedb.anime_multi_platform.pigeon.NativePlayerOpenRequest
import com.animedb.anime_multi_platform.pigeon.NativePlayerStats
import com.animedb.anime_multi_platform.pigeon.NativePlayerTrack
import com.animedb.anime_multi_platform.pigeon.NativePlayerTracks
import com.animedb.anime_multi_platform.pigeon.NativeVideoOutput
import com.animedb.anime_multi_platform.pigeon.PigeonEventSink
import java.util.Locale
import kotlin.math.max

/**
 * Reproductor nativo Android basado en MediaPlayer.
 *
 * Se utiliza como motor de respaldo. ExoPlayer debería seguir siendo el motor
 * principal para contenido HLS/DASH y para una gestión de búfer más precisa.
 *
 * Todos los métodos y callbacks de MediaPlayer se gestionan en el hilo principal.
 */
internal class NativePlayerController(
    private val activity: Activity,
) : NativePlayerEngine {

    override var eventSink: PigeonEventSink<NativePlayerEvent>? = null

    private val mainHandler = Handler(Looper.getMainLooper())
    private val audioManager =
        activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager

    private var mediaPlayer: MediaPlayer? = null
    private var surface: Surface? = null
    private var currentOutput: NativeVideoOutput? = null

    private var prepared = false
    private var playing = false
    private var buffering = true
    private var durationMs = 0L
    private var bufferedPercent = 0
    private var videoWidth = 0
    private var videoHeight = 0
    private var contentFps = 0.0

    private var pendingStartMs = 0L
    private var pendingAutoPlay = true
    private var pendingRate = 1.0f
    private var requestedVolume = 1.0f

    private var openGeneration = 0
    private var activeGeneration = 0

    private var audioFocusRequest: AudioFocusRequest? = null
    private var hasAudioFocus = false
    private var resumeAfterFocusGain = false
    private var volumeDucked = false

    private val audioAttributes: AudioAttributes
        get() = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_MEDIA)
            .setContentType(AudioAttributes.CONTENT_TYPE_MOVIE)
            .build()

    private val audioFocusChangeListener = AudioManager.OnAudioFocusChangeListener { change ->
        when (change) {
            AudioManager.AUDIOFOCUS_GAIN -> {
                if (volumeDucked) {
                    applyOutputVolume(requestedVolume)
                    volumeDucked = false
                }
                if (resumeAfterFocusGain) {
                    resumeAfterFocusGain = false
                    if (pendingAutoPlay && prepared) startInternal()
                }
            }

            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                resumeAfterFocusGain = playing
                pauseForAudioFocus()
            }

            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                if (playing) {
                    applyOutputVolume(requestedVolume * DUCK_VOLUME)
                    volumeDucked = true
                }
            }

            AudioManager.AUDIOFOCUS_LOSS -> {
                resumeAfterFocusGain = false
                pendingAutoPlay = false
                pauseForAudioFocus()
                abandonAudioFocus()
            }
        }
    }

    private val positionTicker = object : Runnable {
        override fun run() {
            val generation = activeGeneration
            val current = mediaPlayer ?: return

            if (generation != openGeneration ||
                !prepared ||
                !playing ||
                buffering
            ) {
                return
            }

            val isActuallyPlaying = try {
                current.isPlaying
            } catch (_: IllegalStateException) {
                false
            } catch (_: RuntimeException) {
                false
            }

            if (!isActuallyPlaying) return

            sendPosition()

            if (generation == openGeneration && playing && !buffering) {
                mainHandler.postDelayed(this, POSITION_INTERVAL_MS)
            }
        }
    }

    override fun open(request: NativePlayerOpenRequest) {
        openGeneration += 1
        activeGeneration = openGeneration
        val generation = activeGeneration

        stopTicker()
        abandonAudioFocus()
        releasePlayer()

        prepared = false
        playing = false
        buffering = true
        durationMs = 0L
        bufferedPercent = 0
        videoWidth = 0
        videoHeight = 0
        contentFps = 0.0

        currentOutput = request.output
        pendingStartMs = max(0L, request.startAtMs)
        pendingAutoPlay = request.autoPlay
        pendingRate = 1.0f
        resumeAfterFocusGain = false
        volumeDucked = false

        activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        val player = MediaPlayer()
        mediaPlayer = player

        try {
            player.setAudioAttributes(audioAttributes)
            player.setWakeMode(activity, PowerManager.PARTIAL_WAKE_LOCK)

            player.setOnPreparedListener { mp ->
                if (!isCurrentGeneration(generation, mp)) return@setOnPreparedListener

                prepared = true
                durationMs = mp.duration.coerceAtLeast(0).toLong()
                videoWidth = mp.videoWidth
                videoHeight = mp.videoHeight
                buffering = false

                applySurface()

                if (pendingRate != 1.0f) {
                    applyRate(mp)
                }
                applyOutputVolume(requestedVolume)

                sendEvent(
                    NativePlayerEvent(
                        type = NativePlayerEventType.PREPARED,
                        durationMs = durationMs,
                        width = videoWidth.toLong(),
                        height = videoHeight.toLong(),
                        buffering = false,
                        contentFps = contentFps.takeIf { it > 0 },
                        tracks = buildTracks(),
                    )
                )

                if (pendingStartMs > 0L) {
                    seekTo(pendingStartMs)
                }

                if (pendingAutoPlay) {
                    startInternal()
                } else {
                    playing = false
                    sendEvent(
                        NativePlayerEvent(
                            type = NativePlayerEventType.PLAYING,
                            playing = false,
                        )
                    )
                }
            }

            player.setOnVideoSizeChangedListener { mp, width, height ->
                if (!isCurrentGeneration(generation, mp)) {
                    return@setOnVideoSizeChangedListener
                }

                if (width > 0 && height > 0 &&
                    (width != videoWidth || height != videoHeight)
                ) {
                    videoWidth = width
                    videoHeight = height
                    sendEvent(
                        NativePlayerEvent(
                            type = NativePlayerEventType.VIDEO_SIZE,
                            width = width.toLong(),
                            height = height.toLong(),
                        )
                    )
                    sendTracks()
                }
            }

            player.setOnBufferingUpdateListener { mp, percent ->
                if (!isCurrentGeneration(generation, mp)) {
                    return@setOnBufferingUpdateListener
                }
                bufferedPercent = percent.coerceIn(0, 100)
            }

            player.setOnInfoListener { mp, what, extra ->
                if (!isCurrentGeneration(generation, mp)) {
                    return@setOnInfoListener true
                }

                when (what) {
                    MediaPlayer.MEDIA_INFO_BUFFERING_START -> {
                        if (!buffering) {
                            buffering = true
                            stopTicker()
                            sendBuffering(true)
                        }
                    }

                    MediaPlayer.MEDIA_INFO_BUFFERING_END,
                    MediaPlayer.MEDIA_INFO_VIDEO_RENDERING_START -> {
                        if (buffering) {
                            buffering = false
                            sendBuffering(false)
                        }
                        if (playing) startTicker()
                    }

                    MediaPlayer.MEDIA_INFO_VIDEO_TRACK_LAGGING -> {
                        sendEvent(
                            NativePlayerEvent(
                                type = NativePlayerEventType.INFO,
                                message = "El decodificador de vídeo va lento",
                                extra = extra.toLong(),
                            )
                        )
                    }
                }
                true
            }

            player.setOnCompletionListener { mp ->
                if (!isCurrentGeneration(generation, mp)) {
                    return@setOnCompletionListener
                }

                playing = false
                buffering = false
                pendingAutoPlay = false
                stopTicker()

                sendEvent(
                    NativePlayerEvent(
                        type = NativePlayerEventType.COMPLETED,
                        completed = true,
                    )
                )
                sendEvent(
                    NativePlayerEvent(
                        type = NativePlayerEventType.PLAYING,
                        playing = false,
                    )
                )
                abandonAudioFocus()
            }

            player.setOnErrorListener { mp, what, extra ->
                if (!isCurrentGeneration(generation, mp)) {
                    return@setOnErrorListener true
                }

                playing = false
                buffering = false
                pendingAutoPlay = false
                stopTicker()

                sendEvent(
                    NativePlayerEvent(
                        type = NativePlayerEventType.ERROR,
                        message = "MediaPlayer ($what/$extra)",
                        extra = extra.toLong(),
                    )
                )
                abandonAudioFocus()
                true
            }

            player.setOnSeekCompleteListener { mp ->
                if (!isCurrentGeneration(generation, mp)) {
                    return@setOnSeekCompleteListener
                }

                buffering = false
                sendBuffering(false)
                sendPosition()
                if (playing) startTicker()
            }

            player.setDataSource(activity, Uri.parse(request.url))
            applySurface()
            player.prepareAsync()
        } catch (error: Exception) {
            if (!isCurrentGeneration(generation, player)) return

            buffering = false
            playing = false
            pendingAutoPlay = false
            stopTicker()
            abandonAudioFocus()

            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.ERROR,
                    message = error.message ?: error.javaClass.simpleName,
                )
            )
        }
    }

    private fun isCurrentGeneration(generation: Int, player: MediaPlayer): Boolean {
        return generation == openGeneration && mediaPlayer === player
    }

    private fun applySurface() {
        val player = mediaPlayer ?: return
        val currentSurface = surface ?: return
        if (!currentSurface.isValid) return

        try {
            player.setSurface(currentSurface)
        } catch (_: IllegalStateException) {
            // El reproductor puede estar liberándose durante un cambio de sesión.
        } catch (_: RuntimeException) {
        }
    }

    override fun attachSurface(surface: Surface) {
        if (!surface.isValid) return
        this.surface = surface
        if (prepared) applySurface()
    }

    override fun detachSurface() {
        surface = null
        try {
            mediaPlayer?.setSurface(null)
        } catch (_: IllegalStateException) {
        } catch (_: RuntimeException) {
        }
    }

    override fun play() {
        pendingAutoPlay = true
        if (!prepared) return
        startInternal()
    }

    private fun startInternal() {
        val player = mediaPlayer ?: return
        if (!prepared) {
            pendingAutoPlay = true
            return
        }

        try {
            requestAudioFocus()
            applyRate(player)
            applyOutputVolume(requestedVolume)
            player.start()

            playing = true
            buffering = false

            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.PLAYING,
                    playing = true,
                )
            )
            startTicker()
        } catch (error: Exception) {
            playing = false
            stopTicker()
            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.ERROR,
                    message = error.message ?: "No se pudo iniciar el vídeo",
                )
            )
            abandonAudioFocus()
        }
    }

    override fun pause() {
        pendingAutoPlay = false
        resumeAfterFocusGain = false
        pauseInternal(abandonFocus = true)
    }

    private fun pauseForAudioFocus() {
        pauseInternal(abandonFocus = false)
    }

    private fun pauseInternal(abandonFocus: Boolean) {
        stopTicker()
        val player = mediaPlayer

        if (!prepared || player == null) {
            playing = false
            if (abandonFocus) abandonAudioFocus()
            return
        }

        try {
            if (player.isPlaying) player.pause()
        } catch (_: IllegalStateException) {
        } catch (_: RuntimeException) {
        }

        playing = false
        sendEvent(
            NativePlayerEvent(
                type = NativePlayerEventType.PLAYING,
                playing = false,
            )
        )
        sendPosition()

        if (abandonFocus) abandonAudioFocus()
    }

    override fun seekTo(positionMs: Long) {
        val player = mediaPlayer ?: return

        if (!prepared) {
            pendingStartMs = max(0L, positionMs)
            return
        }

        val target = positionMs.coerceIn(
            0L,
            if (durationMs > 0L) durationMs else Long.MAX_VALUE,
        )

        try {
            stopTicker()
            buffering = true
            sendBuffering(true)

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                player.seekTo(target, MediaPlayer.SEEK_PREVIOUS_SYNC)
            } else {
                player.seekTo(target.coerceAtMost(Int.MAX_VALUE.toLong()).toInt())
            }
            sendPosition()
        } catch (error: Exception) {
            buffering = false
            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.ERROR,
                    message = error.message ?: "No se pudo mover la posición",
                )
            )
            if (playing) startTicker()
        }
    }

    override fun setVolume(volume: Double) {
        requestedVolume = volume.coerceIn(0.0, 1.0).toFloat()
        if (!volumeDucked) applyOutputVolume(requestedVolume)
    }

    private fun applyOutputVolume(volume: Float) {
        try {
            mediaPlayer?.setVolume(
                volume.coerceIn(0.0f, 1.0f),
                volume.coerceIn(0.0f, 1.0f),
            )
        } catch (_: IllegalStateException) {
        } catch (_: RuntimeException) {
        }
    }

    override fun setRate(rate: Double) {
        pendingRate = rate.coerceIn(0.25, 4.0).toFloat()
        val player = mediaPlayer ?: return
        if (prepared) applyRate(player)
    }

    private fun applyRate(player: MediaPlayer) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                val params = player.playbackParams
                params.setSpeed(pendingRate)
                player.playbackParams = params
            }
        } catch (_: IllegalStateException) {
        } catch (_: IllegalArgumentException) {
        } catch (_: RuntimeException) {
        }
    }

    override fun selectAudioTrack(id: String) {
        val player = mediaPlayer ?: return
        if (!prepared) return

        try {
            val index = id.toIntOrNull()
            if (index == null || index < 0) {
                val firstAudio = firstTrackIndex(
                    MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_AUDIO,
                )
                if (firstAudio >= 0) player.selectTrack(firstAudio)
            } else {
                player.selectTrack(index)
            }
            sendTracks()
        } catch (_: IllegalStateException) {
        } catch (_: RuntimeException) {
        }
    }

    override fun selectSubtitleTrack(id: String?) {
        val player = mediaPlayer ?: return
        if (!prepared) return

        try {
            if (id == null) {
                val info = player.trackInfo ?: return
                for (index in info.indices) {
                    if (info[index].trackType ==
                        MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_SUBTITLE
                    ) {
                        player.deselectTrack(index)
                    }
                }
            } else {
                id.toIntOrNull()?.let { index ->
                    if (index >= 0) player.selectTrack(index)
                }
            }
            sendTracks()
        } catch (_: IllegalStateException) {
        } catch (_: RuntimeException) {
        }
    }

    private fun firstTrackIndex(type: Int): Int {
        val info = try {
            mediaPlayer?.trackInfo
        } catch (_: Exception) {
            null
        } ?: return -1

        for (index in info.indices) {
            if (info[index].trackType == type) return index
        }
        return -1
    }

    override fun getStats(): NativePlayerStats {
        val player = mediaPlayer
        var droppedFrames: Int? = null
        var decodedFrames: Int? = null
        var codec: String? = null
        var fps = contentFps

        if (player != null && prepared) {
            codec = videoMime()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                try {
                    val metrics = player.metrics
                    droppedFrames = metrics
                        .getInt("android.media.mediaplayer.dropped", -1)
                        .takeIf { it >= 0 }
                    decodedFrames = metrics
                        .getInt("android.media.mediaplayer.frames", -1)
                        .takeIf { it >= 0 }

                    val metricFps = metrics.getDouble(
                        "android.media.mediaplayer.frames_per_second",
                        -1.0,
                    )
                    if (metricFps > 0.0) {
                        fps = metricFps
                        contentFps = metricFps
                    }
                } catch (_: Exception) {
                }
            }
        }

        val displayFps = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                activity.display?.refreshRate?.toDouble()
            } else {
                @Suppress("DEPRECATION")
                activity.windowManager.defaultDisplay.refreshRate.toDouble()
            }
        } catch (_: Exception) {
            null
        }

        // MediaPlayer solo ofrece un porcentaje aproximado del contenido almacenado.
        // No permite conocer con precisión cuántos segundos hay por delante.
        val renderer = when (currentOutput) {
            NativeVideoOutput.NATIVE_SURFACE -> "MediaPlayer · SurfaceView"
            NativeVideoOutput.FLUTTER_TEXTURE -> "MediaPlayer · textura Flutter"
            null -> "MediaPlayer"
        }

        return NativePlayerStats(
            width = videoWidth.toLong(),
            height = videoHeight.toLong(),
            bufferedPercent = bufferedPercent.toDouble(),
            bufferSeconds = 0.0,
            decoder = "MediaCodec (sistema)",
            renderer = renderer,
            contentFps = fps.takeIf { it > 0.0 },
            displayFps = displayFps,
            codec = codec,
            droppedFrames = droppedFrames?.toLong(),
            decodedFrames = decodedFrames?.toLong(),
        )
    }

    private fun videoMime(): String? {
        val info = try {
            mediaPlayer?.trackInfo
        } catch (_: Exception) {
            null
        } ?: return null

        for (track in info) {
            if (track.trackType == MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_VIDEO) {
                return try {
                    track.format?.getString(MediaFormat.KEY_MIME)
                        ?.substringAfterLast('/')
                        ?.uppercase(Locale.ROOT)
                } catch (_: Exception) {
                    null
                }
            }
        }
        return null
    }

    private fun sendTracks() {
        val tracks = buildTracks() ?: return
        sendEvent(
            NativePlayerEvent(
                type = NativePlayerEventType.TRACKS,
                tracks = tracks,
            )
        )
    }

    private fun buildTracks(): NativePlayerTracks? {
        val player = mediaPlayer ?: return null
        if (!prepared) return null

        return try {
            val info = player.trackInfo ?: return null
            val audio = mutableListOf<NativePlayerTrack>()
            val subtitle = mutableListOf<NativePlayerTrack>()

            for (index in info.indices) {
                val track = info[index]
                val language = track.language?.takeUnless {
                    it == "und" || it.isEmpty()
                }
                val label = trackLabel(track, index, language)
                val selected = player.getSelectedTrack(track.trackType) == index

                when (track.trackType) {
                    MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_AUDIO -> audio.add(
                        NativePlayerTrack(
                            id = index.toString(),
                            label = label,
                            language = language,
                            selected = selected,
                        )
                    )

                    MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_SUBTITLE -> subtitle.add(
                        NativePlayerTrack(
                            id = index.toString(),
                            label = label,
                            language = language,
                            selected = selected,
                        )
                    )
                }
            }

            val selectedAudio = player
                .getSelectedTrack(MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_AUDIO)
                .takeIf { it >= 0 }
                ?.toString()

            val selectedSubtitle = player
                .getSelectedTrack(MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_SUBTITLE)
                .takeIf { it >= 0 }
                ?.toString()

            NativePlayerTracks(
                audio = audio,
                subtitle = subtitle,
                selectedAudioTrackId = selectedAudio,
                selectedSubtitleTrackId = selectedSubtitle,
            )
        } catch (_: Exception) {
            null
        }
    }

    private fun trackLabel(
        track: MediaPlayer.TrackInfo,
        index: Int,
        language: String?,
    ): String {
        val type = when (track.trackType) {
            MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_AUDIO -> "Audio"
            MediaPlayer.TrackInfo.MEDIA_TRACK_TYPE_SUBTITLE -> "Subtítulo"
            else -> "Pista"
        }

        if (language != null) {
            val display = Locale.forLanguageTag(language)
                .getDisplayLanguage(Locale.forLanguageTag("es"))
            if (display.isNotBlank()) return "$display ($type)"
        }

        return "$type ${index + 1}"
    }

    private fun sendPosition() {
        val player = mediaPlayer ?: return
        if (!prepared) return

        try {
            val position = player.currentPosition.coerceAtLeast(0).toLong()

            // Es una estimación de la posición descargada, no del buffer real
            // disponible desde la posición actual.
            val buffered = if (durationMs > 0L) {
                durationMs * bufferedPercent / 100
            } else {
                0L
            }

            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.POSITION,
                    positionMs = position,
                    bufferedMs = buffered,
                    playing = player.isPlaying,
                )
            )
        } catch (_: IllegalStateException) {
        } catch (_: RuntimeException) {
        }
    }

    private fun sendBuffering(value: Boolean) {
        sendEvent(
            NativePlayerEvent(
                type = NativePlayerEventType.BUFFERING,
                buffering = value,
            )
        )
    }

    private fun startTicker() {
        stopTicker()
        if (prepared && playing && !buffering) {
            mainHandler.postDelayed(positionTicker, POSITION_INTERVAL_MS)
        }
    }

    private fun stopTicker() {
        mainHandler.removeCallbacks(positionTicker)
    }

    private fun sendEvent(event: NativePlayerEvent) {
        eventSink?.success(event)
    }

    private fun requestAudioFocus() {
        if (hasAudioFocus) return

        try {
            val granted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                    .setAudioAttributes(audioAttributes)
                    .setOnAudioFocusChangeListener(audioFocusChangeListener, mainHandler)
                    .setWillPauseWhenDucked(false)
                    .build()

                audioFocusRequest = request
                audioManager.requestAudioFocus(request) ==
                        AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            } else {
                @Suppress("DEPRECATION")
                audioManager.requestAudioFocus(
                    audioFocusChangeListener,
                    AudioManager.STREAM_MUSIC,
                    AudioManager.AUDIOFOCUS_GAIN,
                ) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            }

            hasAudioFocus = granted
        } catch (_: Exception) {
            hasAudioFocus = false
        }
    }

    private fun abandonAudioFocus() {
        if (!hasAudioFocus) return
        hasAudioFocus = false

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                audioFocusRequest?.let {
                    audioManager.abandonAudioFocusRequest(it)
                }
                audioFocusRequest = null
            } else {
                @Suppress("DEPRECATION")
                audioManager.abandonAudioFocus(audioFocusChangeListener)
            }
        } catch (_: Exception) {
        }
    }

    /** Libera el vídeo actual, pero deja la instancia lista para otro open. */
    override fun release() {
        openGeneration += 1
        activeGeneration = openGeneration

        stopTicker()
        pendingAutoPlay = false
        resumeAfterFocusGain = false
        abandonAudioFocus()
        releasePlayer()
        currentOutput = null

        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun releasePlayer() {
        prepared = false
        playing = false
        buffering = false

        val oldPlayer = mediaPlayer
        mediaPlayer = null

        try {
            oldPlayer?.setOnPreparedListener(null)
            oldPlayer?.setOnVideoSizeChangedListener(null)
            oldPlayer?.setOnBufferingUpdateListener(null)
            oldPlayer?.setOnInfoListener(null)
            oldPlayer?.setOnCompletionListener(null)
            oldPlayer?.setOnErrorListener(null)
            oldPlayer?.setOnSeekCompleteListener(null)
        } catch (_: Exception) {
        }

        try {
            oldPlayer?.setSurface(null)
        } catch (_: Exception) {
        }
        try {
            oldPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            oldPlayer?.reset()
        } catch (_: Exception) {
        }
        try {
            oldPlayer?.release()
        } catch (_: Exception) {
        }
    }

    companion object {
        private const val POSITION_INTERVAL_MS = 500L
        private const val DUCK_VOLUME = 0.2f
    }
}
