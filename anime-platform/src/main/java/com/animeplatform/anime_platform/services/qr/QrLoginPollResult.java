package com.animeplatform.anime_platform.services.qr;

import java.time.Instant;

/**
 * Resultado de consultar un ticket QR. Si el estado es CONFIRMED contiene la
 * identidad que debe recibir la sesión en el dispositivo que muestra el QR.
 */
public record QrLoginPollResult(
        QrLoginStatus status,
        Long principalId,
        boolean rememberMe,
        Instant expiresAt
) {
}
