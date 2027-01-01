package com.animeplatform.anime_platform.dtos.qr;

import java.time.OffsetDateTime;

/**
 * Datos para mostrar un QR y consultar su estado.
 *
 * <p>{@code qrData} es lo que se codifica en la imagen. {@code ticket} y
 * {@code claimToken} se quedan únicamente en el dispositivo que muestra el QR
 * para reclamar la sesión cuando el móvil la autorice.</p>
 */
public record QrLoginStartResponse(
        String ticket,
        String claimToken,
        String qrData,
        OffsetDateTime expiresAt,
        long pollIntervalMillis
) {
}
