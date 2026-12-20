package com.animedb.anime_multi_platform

import android.app.Activity
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.Surface
import android.view.WindowManager
import androidx.annotation.OptIn
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.VideoSize
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.analytics.AnalyticsListener
import androidx.media3.exoplayer.mediacodec.MediaCodecInfo
import androidx.media3.exoplayer.mediacodec.MediaCodecSelector
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.exoplayer.trackselection.DefaultTrackSelector
import com.animedb.anime_multi_platform.pigeon.NativePlayerEvent
import com.animedb.anime_multi_platform.pigeon.NativePlayerEventType
import com.animedb.anime_multi_platform.pigeon.NativePlayerOpenRequest
import com.animedb.anime_multi_platform.pigeon.NativePlayerStats
import com.animedb.anime_multi_platform.pigeon.NativePlayerTrack
import com.animedb.anime_multi_platform.pigeon.NativePlayerTracks
import com.animedb.anime_multi_platform.pigeon.PigeonEventSink
import java.util.Locale
import kotlin.math.max

/**
 * Reproductor Android basado en Media3 ExoPlayer.
 *
 * Mantiene el contrato Pigeon y la salida SurfaceView. Los listeners se crean
 * por sesión para impedir que callbacks tardíos de un reproductor anterior
 * modifiquen el estado de una reproducción nueva.
 *
 * Todos los métodos de ExoPlayer se ejecutan en el hilo principal.
 */
@OptIn(UnstableApi::class)
internal class ExoPlayerNativeController(
    private val activity: Activity,
) : NativePlayerEngine {

    override var eventSink: PigeonEventSink<NativePlayerEvent>? = null

    private val mainHandler = Handler(Looper.getMainLooper())

    private var player: ExoPlayer? = null
    private var surface: Surface? = null

    private var playerListener: Player.Listener? = null
    private var playerAnalyticsListener: AnalyticsListener? = null

    private var prepared = false
    private var buffering = true
    private var hasEnded = false
    private var durationMs = 0L
    private var bufferedPercent = 0.0
    private var videoWidth = 0
    private var videoHeight = 0
    private var contentFps = 0.0
    private var fpsSent = false
    private var pendingRate = 1.0f

    private var openGeneration = 0
    private var activeGeneration = 0

    private var decoderName: String? = null
    private var videoMime: String? = null
    private var droppedFrames = 0L
    private var bandwidthKbps: Double? = null

    private val positionTicker = object : Runnable {
        override fun run() {
            val generation = activeGeneration
            val current = player ?: return

            if (generation != openGeneration ||
                !prepared ||
                !current.isPlaying
            ) {
                return
            }

            sendPosition(current)

            if (generation == openGeneration &&
                player === current &&
                prepared &&
                current.isPlaying
            ) {
                mainHandler.postDelayed(this, POSITION_INTERVAL_MS)
            }
        }
    }

    override fun open(request: NativePlayerOpenRequest) {
        openGeneration += 1
        activeGeneration = openGeneration
        val generation = activeGeneration

        stopTicker()
        releasePlayer()

        resetSessionState()
        activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        try {
            val requestedBufferSeconds = request.bufferSeconds.coerceIn(
                MIN_BUFFER_SECONDS,
                MAX_BUFFER_SECONDS,
            )
            val minBufferMs = (requestedBufferSeconds * 1_000L).toInt()
            val maxBufferMs = (requestedBufferSeconds * 2_000L)
                .coerceIn(MIN_MAX_BUFFER_MS, MAX_MAX_BUFFER_MS)
                .toInt()

            val loadControl = DefaultLoadControl.Builder()
                .setBufferDurationsMs(
                    minBufferMs,
                    max(maxBufferMs, minBufferMs),
                    BUFFER_FOR_PLAYBACK_MS,
                    BUFFER_FOR_PLAYBACK_AFTER_REBUFFER_MS,
                )
                .setPrioritizeTimeOverSizeThresholds(true)
                .build()

            val httpFactory = DefaultHttpDataSource.Factory()
                .setUserAgent(USER_AGENT)
                .setConnectTimeoutMs(CONNECT_TIMEOUT_MS)
                .setReadTimeoutMs(READ_TIMEOUT_MS)
                .setAllowCrossProtocolRedirects(true)

            val dataSourceFactory = DefaultDataSource.Factory(activity, httpFactory)

            val trackSelector = DefaultTrackSelector(activity).apply {
                setParameters(
                    buildUponParameters()
                        .setAllowVideoMixedMimeTypeAdaptiveness(true)
                        .setAllowVideoNonSeamlessAdaptiveness(true)
                )
            }

            val renderersFactory = DefaultRenderersFactory(activity)
                .setEnableDecoderFallback(true)
                .setMediaCodecSelector(
                    PreferredVideoDecoderSelector(request.decoderName)
                )

            val exoPlayer = ExoPlayer.Builder(activity)
                .setTrackSelector(trackSelector)
                .setLoadControl(loadControl)
                .setMediaSourceFactory(DefaultMediaSourceFactory(dataSourceFactory))
                .setRenderersFactory(renderersFactory)
                .setWakeMode(C.WAKE_MODE_NETWORK)
                .build()

            player = exoPlayer

            exoPlayer.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(C.USAGE_MEDIA)
                    .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
                    .build(),
                true,
            )
            exoPlayer.setHandleAudioBecomingNoisy(true)
            exoPlayer.volume = 1.0f
            exoPlayer.setPlaybackSpeed(pendingRate)

            val sessionListener = createPlayerListener(generation, exoPlayer)
            val sessionAnalyticsListener =
                createAnalyticsListener(generation, exoPlayer)

            playerListener = sessionListener
            playerAnalyticsListener = sessionAnalyticsListener

            exoPlayer.addListener(sessionListener)
            exoPlayer.addAnalyticsListener(sessionAnalyticsListener)

            surface?.takeIf { it.isValid }?.let(exoPlayer::setVideoSurface)

            val startAt = max(0L, request.startAtMs)
            exoPlayer.setMediaItem(
                MediaItem.fromUri(Uri.parse(request.url)),
                startAt,
            )
            exoPlayer.prepare()
            exoPlayer.playWhenReady = request.autoPlay
        } catch (error: Exception) {
            if (generation != openGeneration) return

            buffering = false
            prepared = false
            stopTicker()

            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.ERROR,
                    message = error.message ?: error.javaClass.simpleName,
                )
            )
        }
    }

    private fun resetSessionState() {
        prepared = false
        buffering = true
        hasEnded = false
        durationMs = 0L
        bufferedPercent = 0.0
        videoWidth = 0
        videoHeight = 0
        contentFps = 0.0
        fpsSent = false
        pendingRate = 1.0f
        decoderName = null
        videoMime = null
        droppedFrames = 0L
        bandwidthKbps = null
    }

    private fun isCurrentSession(
        generation: Int,
        expectedPlayer: ExoPlayer,
    ): Boolean {
        return generation == openGeneration &&
                activeGeneration == generation &&
                player === expectedPlayer
    }

    private fun createPlayerListener(
        generation: Int,
        expectedPlayer: ExoPlayer,
    ): Player.Listener {
        return object : Player.Listener {

            override fun onPlaybackStateChanged(playbackState: Int) {
                if (!isCurrentSession(generation, expectedPlayer)) return

                when (playbackState) {
                    Player.STATE_BUFFERING -> {
                        stopTicker()
                        if (prepared && !buffering) {
                            buffering = true
                            sendBuffering(true)
                        }
                    }

                    Player.STATE_READY -> {
                        if (!prepared) {
                            handlePrepared(expectedPlayer, generation)
                        } else if (buffering) {
                            buffering = false
                            sendBuffering(false)
                        }

                        if (expectedPlayer.isPlaying) startTicker()
                    }

                    Player.STATE_ENDED -> handleCompleted(generation)
                }
            }

            override fun onIsPlayingChanged(isPlaying: Boolean) {
                if (!isCurrentSession(generation, expectedPlayer)) return

                sendEvent(
                    NativePlayerEvent(
                        type = NativePlayerEventType.PLAYING,
                        playing = isPlaying,
                    )
                )

                if (isPlaying && prepared && !buffering) {
                    startTicker()
                } else {
                    stopTicker()
                }
            }

            override fun onVideoSizeChanged(videoSize: VideoSize) {
                if (!isCurrentSession(generation, expectedPlayer)) return

                if (videoSize.width > 0 &&
                    videoSize.height > 0 &&
                    (videoSize.width != videoWidth ||
                            videoSize.height != videoHeight)
                ) {
                    videoWidth = videoSize.width
                    videoHeight = videoSize.height

                    sendEvent(
                        NativePlayerEvent(
                            type = NativePlayerEventType.VIDEO_SIZE,
                            width = videoWidth.toLong(),
                            height = videoHeight.toLong(),
                        )
                    )
                }
            }

            override fun onTracksChanged(tracks: Tracks) {
                if (!isCurrentSession(generation, expectedPlayer)) return
                updateVideoInfoFromTracks(tracks)
                sendTracks()
            }

            override fun onPlayerError(error: PlaybackException) {
                if (!isCurrentSession(generation, expectedPlayer)) return

                buffering = false
                stopTicker()

                val detail = error.message?.takeIf { it.isNotBlank() }
                val message = if (detail != null) {
                    "ExoPlayer (${error.errorCodeName}): $detail"
                } else {
                    "ExoPlayer (${error.errorCodeName})"
                }

                sendEvent(
                    NativePlayerEvent(
                        type = NativePlayerEventType.ERROR,
                        message = message,
                        extra = error.errorCode.toLong(),
                    )
                )
            }
        }
    }

    private fun createAnalyticsListener(
        generation: Int,
        expectedPlayer: ExoPlayer,
    ): AnalyticsListener {
        return object : AnalyticsListener {

            override fun onVideoDecoderInitialized(
                eventTime: AnalyticsListener.EventTime,
                decoderName: String,
                initializedTimestampMs: Long,
                initializationDurationMs: Long,
            ) {
                if (!isCurrentSession(generation, expectedPlayer)) return
                this@ExoPlayerNativeController.decoderName = decoderName
                Log.i(
                    TAG,
                    "ExoPlayer decoder=$decoderName init=${initializationDurationMs}ms",
                )
            }

            override fun onVideoInputFormatChanged(
                eventTime: AnalyticsListener.EventTime,
                format: Format,
                decoderReuseEvaluation: androidx.media3.exoplayer.DecoderReuseEvaluation?,
            ) {
                if (!isCurrentSession(generation, expectedPlayer)) return

                videoMime = format.sampleMimeType
                if (format.frameRate > 0f) {
                    contentFps = format.frameRate.toDouble()
                    sendContentFpsIfNeeded()
                }
            }

            override fun onDroppedVideoFrames(
                eventTime: AnalyticsListener.EventTime,
                droppedFrames: Int,
                elapsedMs: Long,
            ) {
                if (!isCurrentSession(generation, expectedPlayer)) return
                if (droppedFrames > 0) {
                    this@ExoPlayerNativeController.droppedFrames +=
                        droppedFrames.toLong()
                    Log.w(
                        TAG,
                        "ExoPlayer dropped $droppedFrames frames " +
                            "in ${elapsedMs}ms (total=" +
                            "${this@ExoPlayerNativeController.droppedFrames})",
                    )
                }
            }

            override fun onBandwidthEstimate(
                eventTime: AnalyticsListener.EventTime,
                totalLoadTimeMs: Int,
                totalBytesLoaded: Long,
                bitrateEstimate: Long,
            ) {
                if (!isCurrentSession(generation, expectedPlayer)) return
                if (bitrateEstimate > 0L) {
                    bandwidthKbps = bitrateEstimate / 1_000.0
                }
            }
        }
    }

    private fun handlePrepared(
        exoPlayer: ExoPlayer,
        generation: Int,
    ) {
        if (!isCurrentSession(generation, exoPlayer)) return

        prepared = true
        hasEnded = false

        durationMs = exoPlayer.duration
            .takeIf { it > 0L && it != C.TIME_UNSET }
            ?: 0L

        val size = exoPlayer.videoSize
        if (size.width > 0 && size.height > 0) {
            videoWidth = size.width
            videoHeight = size.height
        }

        updateVideoInfoFromTracks(exoPlayer.currentTracks)
        buffering = false

        sendEvent(
            NativePlayerEvent(
                type = NativePlayerEventType.PREPARED,
                durationMs = durationMs,
                width = videoWidth.toLong(),
                height = videoHeight.toLong(),
                buffering = false,
                contentFps = contentFps.takeIf { it > 0.0 },
                tracks = buildTracks(),
            )
        )

        sendPosition(exoPlayer)

        if (exoPlayer.isPlaying) startTicker()
    }

    private fun handleCompleted(generation: Int) {
        if (generation != openGeneration || hasEnded) return

        hasEnded = true
        buffering = false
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
    }

    private fun updateVideoInfoFromTracks(tracks: Tracks) {
        var selectedFormat: Format? = null
        var fallbackFormat: Format? = null

        for (group in tracks.groups) {
            if (group.type != C.TRACK_TYPE_VIDEO || group.length <= 0) continue

            for (index in 0 until group.length) {
                val format = group.getTrackFormat(index)
                if (fallbackFormat == null) fallbackFormat = format
                if (group.isTrackSelected(index)) {
                    selectedFormat = format
                    break
                }
            }
            if (selectedFormat != null) break
        }

        val format = selectedFormat ?: fallbackFormat ?: return

        if (videoWidth <= 0 && format.width > 0) {
            videoWidth = format.width
        }
        if (videoHeight <= 0 && format.height > 0) {
            videoHeight = format.height
        }

        format.sampleMimeType?.let { videoMime = it }

        if (format.frameRate > 0f && contentFps <= 0.0) {
            contentFps = format.frameRate.toDouble()
        }

        sendContentFpsIfNeeded()
    }

    private fun sendContentFpsIfNeeded() {
        if (fpsSent || contentFps <= 0.0) return

        fpsSent = true
        sendEvent(
            NativePlayerEvent(
                type = NativePlayerEventType.CONTENT_FPS,
                contentFps = contentFps,
            )
        )
    }

    override fun attachSurface(newSurface: Surface) {
        if (!newSurface.isValid) return

        surface = newSurface
        try {
            player?.setVideoSurface(newSurface)
        } catch (_: Exception) {
        }
    }

    override fun detachSurface() {
        surface = null
        try {
            player?.setVideoSurface(null)
        } catch (_: Exception) {
        }
    }

    override fun play() {
        val current = player ?: return
        try {
            current.play()
        } catch (error: Exception) {
            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.ERROR,
                    message = error.message ?: "No se pudo iniciar el vídeo",
                )
            )
        }
    }

    override fun pause() {
        stopTicker()
        val current = player ?: return

        try {
            current.pause()
        } catch (_: Exception) {
        }

        sendEvent(
            NativePlayerEvent(
                type = NativePlayerEventType.PLAYING,
                playing = false,
            )
        )
        sendPosition(current)
    }

    override fun seekTo(positionMs: Long) {
        val current = player ?: return
        val limit = durationMs.takeIf { it > 0L } ?: Long.MAX_VALUE
        val target = positionMs.coerceIn(0L, limit)

        try {
            if (hasEnded) hasEnded = false
            current.seekTo(target)
            sendPosition(current)
        } catch (error: Exception) {
            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.ERROR,
                    message = error.message ?: "No se pudo mover la posición",
                )
            )
        }
    }

    override fun setVolume(volume: Double) {
        val value = volume.coerceIn(0.0, 1.0).toFloat()
        try {
            player?.volume = value
        } catch (_: Exception) {
        }
    }

    override fun setRate(rate: Double) {
        pendingRate = rate.coerceIn(MIN_PLAYBACK_RATE, MAX_PLAYBACK_RATE).toFloat()
        try {
            player?.setPlaybackSpeed(pendingRate)
        } catch (_: Exception) {
        }
    }

    override fun selectAudioTrack(id: String) {
        val current = player ?: return

        try {
            val parsed = parseTrackId(id) ?: return
            if (parsed.kind != TRACK_AUDIO) return

            val group = findGroup(
                current.currentTracks,
                C.TRACK_TYPE_AUDIO,
                parsed.groupIndex,
            ) ?: return

            if (parsed.trackIndex !in 0 until group.length) return

            val parameters = current.trackSelectionParameters.buildUpon()
                .clearOverridesOfType(C.TRACK_TYPE_AUDIO)
                .setTrackTypeDisabled(C.TRACK_TYPE_AUDIO, false)
                .addOverride(
                    TrackSelectionOverride(
                        group.mediaTrackGroup,
                        parsed.trackIndex,
                    )
                )
                .build()

            current.trackSelectionParameters = parameters
            sendTracks()
        } catch (_: Exception) {
        }
    }

    override fun selectSubtitleTrack(id: String?) {
        val current = player ?: return

        try {
            val builder = current.trackSelectionParameters.buildUpon()
                .clearOverridesOfType(C.TRACK_TYPE_TEXT)

            if (id == null) {
                builder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
            } else {
                val parsed = parseTrackId(id) ?: return
                if (parsed.kind != TRACK_SUBTITLE) return

                val group = findGroup(
                    current.currentTracks,
                    C.TRACK_TYPE_TEXT,
                    parsed.groupIndex,
                ) ?: return

                if (parsed.trackIndex !in 0 until group.length) return

                builder
                    .setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false)
                    .addOverride(
                        TrackSelectionOverride(
                            group.mediaTrackGroup,
                            parsed.trackIndex,
                        )
                    )
            }

            current.trackSelectionParameters = builder.build()
            sendTracks()
        } catch (_: Exception) {
        }
    }

    private data class ParsedTrackId(
        val kind: Char,
        val groupIndex: Int,
        val trackIndex: Int,
    )

    private fun parseTrackId(id: String): ParsedTrackId? {
        val parts = id.split(':')
        if (parts.size != 3) return null

        val kind = parts[0].firstOrNull() ?: return null
        val groupIndex = parts[1].toIntOrNull() ?: return null
        val trackIndex = parts[2].toIntOrNull() ?: return null

        if (groupIndex < 0 || trackIndex < 0) return null

        return ParsedTrackId(kind, groupIndex, trackIndex)
    }

    private fun findGroup(
        tracks: Tracks,
        type: Int,
        groupIndex: Int,
    ): Tracks.Group? {
        if (groupIndex < 0) return null

        var currentIndex = 0
        for (group in tracks.groups) {
            if (group.type != type) continue

            if (currentIndex == groupIndex) return group
            currentIndex += 1
        }
        return null
    }

    override fun getStats(): NativePlayerStats {
        val current = player

        val position = safeLong { current?.currentPosition } ?: 0L
        val buffered = safeLong { current?.bufferedPosition } ?: 0L
        val duration = safeLong { current?.duration }
            ?.takeIf { it > 0L && it != C.TIME_UNSET }
            ?: durationMs

        bufferedPercent = if (duration > 0L) {
            (buffered.toDouble() * 100.0 / duration)
                .coerceIn(0.0, 100.0)
        } else {
            0.0
        }

        val bufferSeconds = ((buffered - position) / 1_000.0)
            .coerceAtLeast(0.0)

        val format = videoFormat(current)
        val codec = (format?.sampleMimeType ?: videoMime)
            ?.substringAfterLast('/')
            ?.uppercase(Locale.ROOT)

        val fps = when {
            contentFps > 0.0 -> contentFps
            format != null && format.frameRate > 0f ->
                format.frameRate.toDouble()
            else -> 0.0
        }

        val displayFps = getDisplayRefreshRate()

        return NativePlayerStats(
            width = videoWidth.toLong(),
            height = videoHeight.toLong(),
            bufferedPercent = bufferedPercent,
            bufferSeconds = bufferSeconds,
            bandwidthKbps = bandwidthKbps,
            decoder = decoderName ?: "MediaCodec (ExoPlayer)",
            renderer = "ExoPlayer · textura Flutter",
            contentFps = fps.takeIf { it > 0.0 },
            displayFps = displayFps,
            codec = codec,
            droppedFrames = droppedFrames,
            decodedFrames = null,
        )
    }

    private inline fun safeLong(block: () -> Long?): Long? {
        return try {
            block()
        } catch (_: Exception) {
            null
        }
    }

    private fun getDisplayRefreshRate(): Double? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                activity.display?.refreshRate?.toDouble()
            } else {
                @Suppress("DEPRECATION")
                activity.windowManager.defaultDisplay.refreshRate.toDouble()
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun videoFormat(exoPlayer: ExoPlayer?): Format? {
        val tracks = exoPlayer?.currentTracks ?: return null
        var fallback: Format? = null

        for (group in tracks.groups) {
            if (group.type != C.TRACK_TYPE_VIDEO || group.length <= 0) continue

            for (index in 0 until group.length) {
                val format = group.getTrackFormat(index)
                if (fallback == null) fallback = format
                if (group.isTrackSelected(index)) return format
            }
        }
        return fallback
    }

    private fun buildTracks(): NativePlayerTracks? {
        val current = player ?: return null
        val tracks = current.currentTracks
        if (tracks.isEmpty) return null

        val audio = mutableListOf<NativePlayerTrack>()
        val subtitle = mutableListOf<NativePlayerTrack>()

        var selectedAudio: String? = null
        var selectedSubtitle: String? = null
        var audioGroupIndex = 0
        var subtitleGroupIndex = 0

        for (group in tracks.groups) {
            when (group.type) {
                C.TRACK_TYPE_AUDIO -> {
                    val groupIndex = audioGroupIndex++
                    for (index in 0 until group.length) {
                        val format = group.getTrackFormat(index)
                        val id = "$TRACK_AUDIO:$groupIndex:$index"
                        val language = format.language
                            ?.takeUnless { it == "und" || it.isEmpty() }
                        val selected = group.isTrackSelected(index)

                        audio.add(
                            NativePlayerTrack(
                                id = id,
                                label = trackLabel(
                                    format,
                                    index,
                                    language,
                                    "Audio",
                                ),
                                language = language,
                                selected = selected,
                            )
                        )
                        if (selected) selectedAudio = id
                    }
                }

                C.TRACK_TYPE_TEXT -> {
                    val groupIndex = subtitleGroupIndex++
                    for (index in 0 until group.length) {
                        val format = group.getTrackFormat(index)
                        val id = "$TRACK_SUBTITLE:$groupIndex:$index"
                        val language = format.language
                            ?.takeUnless { it == "und" || it.isEmpty() }
                        val selected = group.isTrackSelected(index)

                        subtitle.add(
                            NativePlayerTrack(
                                id = id,
                                label = trackLabel(
                                    format,
                                    index,
                                    language,
                                    "Subtítulo",
                                ),
                                language = language,
                                selected = selected,
                            )
                        )
                        if (selected) selectedSubtitle = id
                    }
                }
            }
        }

        return NativePlayerTracks(
            audio = audio,
            subtitle = subtitle,
            selectedAudioTrackId = selectedAudio,
            selectedSubtitleTrackId = selectedSubtitle,
        )
    }

    private fun trackLabel(
        format: Format,
        index: Int,
        language: String?,
        type: String,
    ): String {
        val explicit = format.label?.trim()
        if (!explicit.isNullOrEmpty()) return "$explicit ($type)"

        if (language != null) {
            val display = Locale.forLanguageTag(language)
                .getDisplayLanguage(Locale("es"))
            if (display.isNotBlank()) return "$display ($type)"
        }

        return "$type ${index + 1}"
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

    private fun sendPosition() {
        val current = player ?: return
        sendPosition(current)
    }

    private fun sendPosition(current: ExoPlayer) {
        if (!prepared || current !== player) return

        try {
            val position = current.currentPosition.coerceAtLeast(0L)
            val buffered = current.bufferedPosition.coerceAtLeast(0L)
            val duration = current.duration
                .takeIf { it > 0L && it != C.TIME_UNSET }
                ?: durationMs

            if (duration > 0L) durationMs = duration

            bufferedPercent = if (duration > 0L) {
                (buffered.toDouble() * 100.0 / duration)
                    .coerceIn(0.0, 100.0)
            } else {
                0.0
            }

            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.POSITION,
                    positionMs = position,
                    bufferedMs = buffered,
                    playing = current.isPlaying,
                )
            )
        } catch (_: Exception) {
        }
    }

    private fun startTicker() {
        stopTicker()
        val current = player ?: return

        if (prepared && !buffering && current.isPlaying) {
            mainHandler.postDelayed(positionTicker, POSITION_INTERVAL_MS)
        }
    }

    private fun stopTicker() {
        mainHandler.removeCallbacks(positionTicker)
    }

    private fun sendBuffering(value: Boolean) {
        sendEvent(
            NativePlayerEvent(
                type = NativePlayerEventType.BUFFERING,
                buffering = value,
            )
        )
    }

    private fun sendEvent(event: NativePlayerEvent) {
        eventSink?.success(event)
    }

    override fun release() {
        openGeneration += 1
        activeGeneration = openGeneration

        stopTicker()
        releasePlayer()

        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun releasePlayer() {
        prepared = false
        buffering = false
        hasEnded = false

        val oldPlayer = player
        player = null

        val oldListener = playerListener
        val oldAnalyticsListener = playerAnalyticsListener
        playerListener = null
        playerAnalyticsListener = null

        if (oldPlayer != null) {
            try {
                oldListener?.let(oldPlayer::removeListener)
                oldAnalyticsListener?.let(oldPlayer::removeAnalyticsListener)
            } catch (_: Exception) {
            }

            try {
                oldPlayer.clearVideoSurface()
            } catch (_: Exception) {
                try {
                    oldPlayer.setVideoSurface(null)
                } catch (_: Exception) {
                }
            }

            try {
                oldPlayer.release()
            } catch (_: Exception) {
            }
        }
    }

    companion object {
        private const val TAG = "AnimeDBPlayer"
        private const val POSITION_INTERVAL_MS = 500L

        private const val MIN_BUFFER_SECONDS = 10L
        private const val MAX_BUFFER_SECONDS = 60L
        private const val MIN_MAX_BUFFER_MS = 30_000L
        private const val MAX_MAX_BUFFER_MS = 120_000L

        private const val BUFFER_FOR_PLAYBACK_MS = 2_000
        private const val BUFFER_FOR_PLAYBACK_AFTER_REBUFFER_MS = 5_000

        private const val CONNECT_TIMEOUT_MS = 15_000
        private const val READ_TIMEOUT_MS = 20_000
        private const val USER_AGENT = "AnimeDB-Android"

        private const val MIN_PLAYBACK_RATE = 0.25
        private const val MAX_PLAYBACK_RATE = 4.0

        private const val TRACK_AUDIO = 'a'
        private const val TRACK_SUBTITLE = 's'
    }
}

/**
 * Fuerza el decodificador elegido en Ajustes.
 *
 * No basta con ponerlo primero: [androidx.media3.exoplayer.video.MediaCodecVideoRenderer]
 * vuelve a ordenar la lista con `getDecoderInfosSortedByFormatSupport` y el
 * decodificador preferido puede acabar al final. Devolver solo el elegido
 * impide que Media3 lo sustituya por otro; si el usuario elige «Automático»
 * se conserva la lista completa del sistema.
 */
@OptIn(UnstableApi::class)
private class PreferredVideoDecoderSelector(
    private val preferredName: String?,
) : MediaCodecSelector {

    override fun getDecoderInfos(
        mimeType: String,
        requiresSecureDecoder: Boolean,
        requiresTunnelingDecoder: Boolean,
    ): List<MediaCodecInfo> {
        val infos = MediaCodecSelector.DEFAULT.getDecoderInfos(
            mimeType,
            requiresSecureDecoder,
            requiresTunnelingDecoder,
        )
        val name = preferredName?.trim()?.takeIf { it.isNotEmpty() } ?: return infos
        if (!mimeType.startsWith("video/")) {
            return infos
        }
        val chosen = infos.firstOrNull { it.name == name }
        if (chosen == null) {
            Log.w(
                "AnimeDBPlayer",
                "decoder $name no disponible para $mimeType; se usa el sistema",
            )
            return infos
        }
        Log.i("AnimeDBPlayer", "decoder forzado $name para $mimeType")
        return listOf(chosen)
    }
}
