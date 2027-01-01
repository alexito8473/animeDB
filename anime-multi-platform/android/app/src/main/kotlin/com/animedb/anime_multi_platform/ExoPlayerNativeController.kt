package com.animedb.anime_multi_platform

import android.app.Activity
import android.media.MediaCodecList
import android.media.MediaFormat
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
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
import com.animedb.anime_multi_platform.pigeon.NativeVideoOutput
import com.animedb.anime_multi_platform.pigeon.PigeonEventSink
import java.util.Locale
import kotlin.math.max

/**
 * Reproductor Android basado en Media3 ExoPlayer.
 *
 * Mantiene el contrato Pigeon y la salida SurfaceView/Textura. Los listeners se
 * crean por sesión para impedir que callbacks tardíos de un reproductor anterior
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
    private var windowDroppedFrames = 0L
    private var windowStartElapsedMs = 0L
    private var softwareFallbackTriggered = false
    private var bandwidthKbps: Double? = null

    private var currentRequest: NativePlayerOpenRequest? = null
    private var currentAttemptDecoder: String? = null
    private val attemptedDecoders = mutableSetOf<String>()
    private val sessionFailedDecoders = mutableSetOf<String>()
    private var decoderRetries = 0
    private var renderedFirstFrame = false
    private var recoveringDecoder = false
    private var attemptStartPositionMs = 0L
    private var noFrameWatchdogScheduled = false
    private var noFrameWatchdogStartedElapsedMs = 0L
    private var currentVolume = 1.0f

    private val noFrameWatchdog: Runnable = object : Runnable {
        override fun run() {
            noFrameWatchdogScheduled = false
            val generation = activeGeneration
            val current = player ?: return

            if (generation != openGeneration ||
                !isCurrentSession(generation, current) ||
                renderedFirstFrame ||
                !expectsVideoFrames(current)
            ) {
                noFrameWatchdogStartedElapsedMs = 0L
                return
            }

            val startedAt = noFrameWatchdogStartedElapsedMs
            if (startedAt == 0L) {
                noFrameWatchdogStartedElapsedMs = SystemClock.elapsedRealtime()
                scheduleNoFrameWatchdog()
                return
            }

            val elapsedMs = SystemClock.elapsedRealtime() - startedAt
            val remainingMs = NO_FRAME_TIMEOUT_MS - elapsedMs
            if (remainingMs > 0L) {
                noFrameWatchdogScheduled = true
                mainHandler.postDelayed(this, remainingMs)
                return
            }

            Log.w(
                TAG,
                "decoder=${decoderName ?: currentAttemptDecoder} " +
                        "sin primer fotograma tras ${elapsedMs}ms reales",
            )
            recoverFromDecoderFailure("no ha mostrado imagen")
        }
    }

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
        currentRequest = request
        val requestedDecoderName = request.decoderName
            ?.trim()
            ?.takeIf { it.isNotEmpty() }
        attemptedDecoders.clear()
        sessionFailedDecoders.clear()
        decoderRetries = 0
        recoveringDecoder = false
        softwareFallbackTriggered = false
        currentVolume = 1.0f
        resetSessionState()
        activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)

        startAttempt(
            decoderName = requestedDecoderName,
            startAtMs = max(0L, request.startAtMs),
            autoPlay = request.autoPlay,
            retry = false,
        )
    }

    private fun startAttempt(
        decoderName: String?,
        startAtMs: Long,
        autoPlay: Boolean,
        retry: Boolean,
    ) {
        val request = currentRequest ?: return

        openGeneration += 1
        activeGeneration = openGeneration
        val generation = activeGeneration

        stopTicker()
        stopNoFrameWatchdog()
        releasePlayer()

        prepared = false
        buffering = true
        hasEnded = false
        renderedFirstFrame = false
        this.decoderName = null
        currentAttemptDecoder = decoderName
        if (!decoderName.isNullOrEmpty()) {
            attemptedDecoders.add(decoderName)
        }
        attemptStartPositionMs = max(0L, startAtMs)
        resetDropWindow()

        if (retry) {
            sendBuffering(true)
        }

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

            val excludedDecoders = if (decoderName == null) {
                DecoderFailureStore.failed(activity)
            } else {
                emptySet()
            }
            val renderersFactory = DefaultRenderersFactory(activity)
                .setEnableDecoderFallback(true)
                .forceEnableMediaCodecAsynchronousQueueing()
                .setMediaCodecSelector(
                    PreferredVideoDecoderSelector(decoderName, excludedDecoders)
                )

            val exoPlayer = ExoPlayer.Builder(activity)
                .setTrackSelector(trackSelector)
                .setLoadControl(loadControl)
                .setMediaSourceFactory(DefaultMediaSourceFactory(dataSourceFactory))
                .setRenderersFactory(renderersFactory)
                .setWakeMode(C.WAKE_MODE_NETWORK)
                .build()

            player = exoPlayer

            exoPlayer.videoChangeFrameRateStrategy = C.VIDEO_CHANGE_FRAME_RATE_STRATEGY_OFF
            exoPlayer.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(C.USAGE_MEDIA)
                    .setContentType(C.AUDIO_CONTENT_TYPE_MOVIE)
                    .build(),
                true,
            )
            exoPlayer.setHandleAudioBecomingNoisy(true)
            exoPlayer.volume = currentVolume
            exoPlayer.setPlaybackSpeed(pendingRate)

            val sessionListener = createPlayerListener(generation, exoPlayer)
            val sessionAnalyticsListener =
                createAnalyticsListener(generation, exoPlayer)

            playerListener = sessionListener
            playerAnalyticsListener = sessionAnalyticsListener

            exoPlayer.addListener(sessionListener)
            exoPlayer.addAnalyticsListener(sessionAnalyticsListener)

            surface?.takeIf { it.isValid }?.let(exoPlayer::setVideoSurface)

            exoPlayer.setMediaItem(
                MediaItem.fromUri(Uri.parse(request.url)),
                max(0L, startAtMs),
            )
            exoPlayer.prepare()
            exoPlayer.playWhenReady = autoPlay
        } catch (error: Exception) {
            if (generation != openGeneration) return

            buffering = false
            prepared = false
            stopTicker()
            stopNoFrameWatchdog()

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
        renderedFirstFrame = false
        currentAttemptDecoder = null
        attemptStartPositionMs = 0L
        resetDropWindow()
    }

    private fun resetDropWindow() {
        windowDroppedFrames = 0L
        windowStartElapsedMs = SystemClock.elapsedRealtime()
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
                        stopNoFrameWatchdog()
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

                        resetDropWindow()
                        if (expectedPlayer.isPlaying) startTicker()
                        updateNoFrameWatchdog()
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

                resetDropWindow()
                if (isPlaying && prepared && !buffering) {
                    startTicker()
                } else {
                    stopTicker()
                }
                updateNoFrameWatchdog()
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
                stopNoFrameWatchdog()

                val detail = error.message?.takeIf { it.isNotBlank() }
                val errorLabel = if (detail != null) {
                    "ExoPlayer (${error.errorCodeName}): $detail"
                } else {
                    "ExoPlayer (${error.errorCodeName})"
                }

                if (error.errorCode in DECODER_ERROR_CODES) {
                    val persistFailure =
                        error.errorCode != PlaybackException.ERROR_CODE_DECODING_FORMAT_EXCEEDS_CAPABILITIES &&
                                error.errorCode != PlaybackException.ERROR_CODE_DECODING_FORMAT_UNSUPPORTED &&
                                error.errorCode != PlaybackException.ERROR_CODE_DECODING_RESOURCES_RECLAIMED
                    if (recoverFromDecoderFailure(
                            reason = error.errorCodeName,
                            persistFailure = persistFailure,
                            detail = errorLabel,
                        )
                    ) {
                        return
                    }
                }

                sendEvent(
                    NativePlayerEvent(
                        type = NativePlayerEventType.ERROR,
                        message = errorLabel,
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
                resetDropWindow()
                if (decoderName.isNotBlank()) {
                    attemptedDecoders.add(decoderName)
                }
                renderedFirstFrame = false
                stopNoFrameWatchdog()
                updateNoFrameWatchdog()
                Log.i(
                    TAG,
                    "ExoPlayer decoder=$decoderName init=${initializationDurationMs}ms",
                )
            }

            override fun onRenderedFirstFrame(
                eventTime: AnalyticsListener.EventTime,
                output: Any,
                renderTimeMs: Long,
            ) {
                if (!isCurrentSession(generation, expectedPlayer)) return
                renderedFirstFrame = true
                stopNoFrameWatchdog()
                val workingDecoder = decoderName ?: currentAttemptDecoder
                if (workingDecoder != null && !isSoftwareDecoder(workingDecoder)) {
                    DecoderFailureStore.markWorking(activity, workingDecoder)
                }
                for (failed in sessionFailedDecoders) {
                    if (failed != workingDecoder) {
                        DecoderFailureStore.markFailed(activity, failed)
                    }
                }
                sessionFailedDecoders.clear()
                Log.i(
                    TAG,
                    "ExoPlayer primer fotograma decoder=$workingDecoder",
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
                if (droppedFrames <= 0) return

                this@ExoPlayerNativeController.droppedFrames += droppedFrames.toLong()
                windowDroppedFrames += droppedFrames.toLong()

                val nowElapsedMs = SystemClock.elapsedRealtime()
                if (windowStartElapsedMs == 0L) {
                    windowStartElapsedMs = nowElapsedMs
                }
                val windowMs = (nowElapsedMs - windowStartElapsedMs).coerceAtLeast(1L)

                Log.w(
                    TAG,
                    "ExoPlayer dropped $droppedFrames frames " +
                            "in ${elapsedMs}ms (total=" +
                            "${this@ExoPlayerNativeController.droppedFrames})",
                )

                val activeDecoder = decoderName ?: currentAttemptDecoder ?: return
                val userForcedDecoder = currentRequest?.decoderName
                    ?.trim()
                    ?.takeIf { it.isNotEmpty() } != null

                if (userForcedDecoder ||
                    softwareFallbackTriggered ||
                    !isSoftwareDecoder(activeDecoder) ||
                    windowMs < DROP_WINDOW_MS
                ) {
                    return
                }

                val fps = contentFps.takeIf { it > 0.0 } ?: 30.0
                val expectedFrames = (fps * (windowMs / 1_000.0)).coerceAtLeast(1.0)
                val dropRatio = windowDroppedFrames.toDouble() / expectedFrames

                resetDropWindow()

                if (dropRatio >= MAX_SW_DROP_RATIO && decoderRetries < MAX_DECODER_RETRIES) {
                    val hasHardwareCandidate = chooseNextDecoder(
                        extraExcluded = activeDecoder,
                        preferHardwareOnly = true,
                    ) != null

                    if (hasHardwareCandidate) {
                        softwareFallbackTriggered = true
                        recoverFromDecoderFailure(
                            reason = "drops en software (${(dropRatio * 100).toInt()}%)",
                            persistFailure = true,
                        )
                    } else {
                        softwareFallbackTriggered = true
                        sendEvent(
                            NativePlayerEvent(
                                type = NativePlayerEventType.INFO,
                                message = "Decodificador software $activeDecoder con drops " +
                                        "(${(dropRatio * 100).toInt()}%) sin alternativa hardware",
                            )
                        )
                    }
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

    private fun expectsVideoFrames(current: ExoPlayer): Boolean {
        if (!prepared || buffering || !current.isPlaying) return false
        val activeSurface = surface
        if (activeSurface == null || !activeSurface.isValid) return false
        val format = videoFormat(current) ?: return false
        return format.sampleMimeType?.startsWith("video/") == true ||
                format.width > 0
    }

    private fun updateNoFrameWatchdog() {
        if (renderedFirstFrame) {
            stopNoFrameWatchdog()
            return
        }
        val current = player
        if (current == null || !expectsVideoFrames(current)) {
            stopNoFrameWatchdog()
            return
        }
        scheduleNoFrameWatchdog()
    }

    private fun scheduleNoFrameWatchdog() {
        if (noFrameWatchdogScheduled) return
        if (noFrameWatchdogStartedElapsedMs == 0L) {
            noFrameWatchdogStartedElapsedMs = SystemClock.elapsedRealtime()
        }
        val elapsedMs = SystemClock.elapsedRealtime() - noFrameWatchdogStartedElapsedMs
        val remainingMs = (NO_FRAME_TIMEOUT_MS - elapsedMs).coerceAtLeast(1L)
        noFrameWatchdogScheduled = true
        mainHandler.postDelayed(noFrameWatchdog, remainingMs)
    }

    private fun stopNoFrameWatchdog() {
        noFrameWatchdogScheduled = false
        noFrameWatchdogStartedElapsedMs = 0L
        mainHandler.removeCallbacks(noFrameWatchdog)
    }

    private fun recoverFromDecoderFailure(
        reason: String,
        persistFailure: Boolean = true,
        detail: String? = null,
    ): Boolean {
        if (recoveringDecoder) return true

        val current = player
        val failedDecoder = normalizeDecoderName(decoderName)
            ?: normalizeDecoderName(currentAttemptDecoder)
        if (failedDecoder != null) {
            attemptedDecoders.add(failedDecoder)
            if (persistFailure) {
                sessionFailedDecoders.add(failedDecoder)
            }
        }

        val next = chooseNextDecoder(failedDecoder)
        if (next != null && decoderRetries < MAX_DECODER_RETRIES) {
            val position = safeLong { current?.currentPosition }
                ?.coerceAtLeast(0L)
                ?: attemptStartPositionMs
            val shouldPlay = try {
                current?.playWhenReady ?: false
            } catch (_: Exception) {
                false
            }
            val message = if (failedDecoder != null) {
                "El decodificador $failedDecoder falló ($reason); probando $next"
            } else {
                "El decodificador de vídeo falló ($reason); probando $next"
            }
            Log.w(TAG, message)
            sendEvent(
                NativePlayerEvent(
                    type = NativePlayerEventType.INFO,
                    message = message,
                )
            )

            decoderRetries += 1
            recoveringDecoder = true
            try {
                startAttempt(
                    decoderName = next,
                    startAtMs = position,
                    autoPlay = shouldPlay,
                    retry = true,
                )
            } finally {
                recoveringDecoder = false
            }
            return true
        }

        stopTicker()
        stopNoFrameWatchdog()
        buffering = false
        prepared = false

        val failureDetail = detail ?: reason
        val message = if (failedDecoder != null) {
            "No se pudo reproducir el vídeo: el decodificador " +
                    "$failedDecoder falló ($failureDetail)"
        } else {
            "No se pudo reproducir el vídeo: falló el decodificador " +
                    "($failureDetail)"
        }
        Log.e(TAG, message)
        sendEvent(
            NativePlayerEvent(
                type = NativePlayerEventType.ERROR,
                message = message,
                extra = EXTRA_DECODER_RECOVERY_FAILED,
            )
        )
        return true
    }

    private fun chooseNextDecoder(
        extraExcluded: String?,
        preferHardwareOnly: Boolean = false,
    ): String? {
        val blocked = mutableSetOf<String>()
        blocked.addAll(attemptedDecoders)
        blocked.addAll(DecoderFailureStore.failed(activity))
        extraExcluded?.let(blocked::add)

        val candidates = queryVideoDecoderCandidates(videoMime)
            .filter { it.name !in blocked }

        if (preferHardwareOnly) {
            return candidates.firstOrNull { it.hardware && !isSoftwareDecoder(it.name) }?.name
        }
        return candidates.firstOrNull()?.name
    }

    private data class DecoderCandidate(
        val name: String,
        val hardware: Boolean,
    )

    private fun queryVideoDecoderCandidates(mime: String?): List<DecoderCandidate> {
        val wantedTypes = if (!mime.isNullOrBlank()) {
            setOf(mime)
        } else {
            setOf(
                MediaFormat.MIMETYPE_VIDEO_AVC,
                MediaFormat.MIMETYPE_VIDEO_HEVC,
            )
        }

        val result = mutableListOf<DecoderCandidate>()
        val seen = mutableSetOf<String>()
        try {
            val codecList = MediaCodecList(MediaCodecList.ALL_CODECS)
            for (info in codecList.codecInfos) {
                if (info.isEncoder) continue
                if (info.supportedTypes.none { it in wantedTypes }) continue
                if (!seen.add(info.name)) continue

                val alias = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    info.isAlias
                } else {
                    false
                }
                if (alias) continue

                val hardware = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    info.isHardwareAccelerated && !isSoftwareDecoder(info.name)
                } else {
                    !isSoftwareDecoder(info.name)
                }
                result.add(DecoderCandidate(info.name, hardware))
            }
        } catch (_: Throwable) {
        }

        return result.sortedWith(
            compareByDescending<DecoderCandidate> { it.hardware }
                .thenBy { decoderPriority(it) }
                .thenBy { it.name }
        )
    }

    private fun isSoftwareDecoder(name: String): Boolean {
        val lower = name.lowercase(Locale.ROOT)
        return lower.startsWith("c2.android.") ||
                lower.startsWith("omx.google.") ||
                lower.contains(".sw.")
    }

    private fun decoderPriority(candidate: DecoderCandidate): Int {
        val isSw = isSoftwareDecoder(candidate.name)
        return when {
            candidate.hardware && !isSw && candidate.name.startsWith("c2.", true) -> 0
            candidate.hardware && !isSw -> 1
            !isSw -> 2
            candidate.name.startsWith("c2.android.", true) -> 8
            else -> 9
        }
    }

    private fun normalizeDecoderName(name: String?): String? {
        return name?.trim()?.takeIf { it.isNotEmpty() }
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
        updateNoFrameWatchdog()
    }

    private fun handleCompleted(generation: Int) {
        if (generation != openGeneration || hasEnded) return

        hasEnded = true
        buffering = false
        stopTicker()
        stopNoFrameWatchdog()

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

    override fun attachSurface(surface: Surface) {
        if (!surface.isValid) return

        this.surface = surface
        try {
            player?.setVideoSurface(surface)
        } catch (_: Exception) {
        }
        updateNoFrameWatchdog()
    }

    override fun detachSurface() {
        surface = null
        stopNoFrameWatchdog()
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
            resetDropWindow()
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
        currentVolume = value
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

        val counters = try {
            current?.videoDecoderCounters
        } catch (_: Exception) {
            null
        }
        val decodedFrames = counters?.renderedOutputBufferCount?.toLong()
        val totalDroppedFrames = max(
            droppedFrames,
            counters?.droppedBufferCount?.toLong() ?: 0L,
        )
        val renderer = when (currentRequest?.output) {
            NativeVideoOutput.NATIVE_SURFACE -> "ExoPlayer · SurfaceView"
            NativeVideoOutput.FLUTTER_TEXTURE -> "ExoPlayer · textura Flutter"
            null -> "ExoPlayer"
        }

        return NativePlayerStats(
            width = videoWidth.toLong(),
            height = videoHeight.toLong(),
            bufferedPercent = bufferedPercent,
            bufferSeconds = bufferSeconds,
            bandwidthKbps = bandwidthKbps,
            decoder = decoderName ?: "MediaCodec (ExoPlayer)",
            renderer = renderer,
            contentFps = fps.takeIf { it > 0.0 },
            displayFps = displayFps,
            codec = codec,
            droppedFrames = totalDroppedFrames,
            decodedFrames = decodedFrames,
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
                .getDisplayLanguage(Locale.forLanguageTag("es"))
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
        stopNoFrameWatchdog()
        releasePlayer()
        currentRequest = null
        currentAttemptDecoder = null
        attemptedDecoders.clear()
        sessionFailedDecoders.clear()
        decoderRetries = 0
        softwareFallbackTriggered = false

        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    private fun releasePlayer() {
        stopNoFrameWatchdog()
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

        private const val NO_FRAME_TIMEOUT_MS = 5_000L
        private const val MAX_DECODER_RETRIES = 6

        private const val DROP_WINDOW_MS = 2_500L
        private const val MAX_SW_DROP_RATIO = 0.25

        /** Código de error para que Flutter active el respaldo MediaPlayer. */
        private const val EXTRA_DECODER_RECOVERY_FAILED = -7001L

        private val DECODER_ERROR_CODES = setOf(
            PlaybackException.ERROR_CODE_DECODER_INIT_FAILED,
            PlaybackException.ERROR_CODE_DECODER_QUERY_FAILED,
            PlaybackException.ERROR_CODE_DECODING_FAILED,
            PlaybackException.ERROR_CODE_DECODING_FORMAT_EXCEEDS_CAPABILITIES,
            PlaybackException.ERROR_CODE_DECODING_FORMAT_UNSUPPORTED,
            PlaybackException.ERROR_CODE_DECODING_RESOURCES_RECLAIMED,
        )

        private const val MIN_BUFFER_SECONDS = 10L
        private const val MAX_BUFFER_SECONDS = 60L
        private const val MIN_MAX_BUFFER_MS = 30_000L
        private const val MAX_MAX_BUFFER_MS = 120_000L

        private const val BUFFER_FOR_PLAYBACK_MS = 2_000
        private const val BUFFER_FOR_PLAYBACK_AFTER_REBUFFER_MS = 7_000

        private const val CONNECT_TIMEOUT_MS = 15_000
        private const val READ_TIMEOUT_MS = 20_000
        private const val USER_AGENT = "AnimeDB-Android"

        private const val MIN_PLAYBACK_RATE = 0.25
        private const val MAX_PLAYBACK_RATE = 4.0

        private const val TRACK_AUDIO = 'a'
        private const val TRACK_SUBTITLE = 's'
    }
}

@OptIn(UnstableApi::class)
private class PreferredVideoDecoderSelector(
    private val preferredName: String?,
    private val excludedNames: Set<String> = emptySet(),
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
        if (!mimeType.startsWith("video/")) {
            return infos
        }

        val name = preferredName?.trim()?.takeIf { it.isNotEmpty() }
        if (name != null) {
            val chosen = infos.firstOrNull { it.name == name }
            if (chosen == null) {
                Log.w(
                    "AnimeDBPlayer",
                    "decoder $name no disponible para $mimeType; se usa el sistema",
                )
                return infos.sortedBy { isSoftwareCodec(it.name) }
            }
            Log.i("AnimeDBPlayer", "decoder forzado $name para $mimeType")
            return listOf(chosen)
        }

        val filtered = if (excludedNames.isNotEmpty()) {
            infos.filter { it.name !in excludedNames }.ifEmpty { infos }
        } else {
            infos
        }

        val ordered = filtered.sortedBy { isSoftwareCodec(it.name) }
        if (excludedNames.isNotEmpty()) {
            Log.i(
                "AnimeDBPlayer",
                "decoders descartados para $mimeType: " +
                        excludedNames.joinToString(),
            )
        }
        return ordered
    }

    private fun isSoftwareCodec(name: String): Boolean {
        val lower = name.lowercase(Locale.ROOT)
        return lower.startsWith("c2.android.") ||
                lower.startsWith("omx.google.") ||
                lower.contains(".sw.")
    }
}
