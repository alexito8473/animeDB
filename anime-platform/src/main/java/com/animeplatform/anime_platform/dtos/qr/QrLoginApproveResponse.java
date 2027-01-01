package com.animeplatform.anime_platform.dtos.qr;

import java.time.OffsetDateTime;

public record QrLoginApproveResponse(
        String status,
        OffsetDateTime expiresAt
) {
}
