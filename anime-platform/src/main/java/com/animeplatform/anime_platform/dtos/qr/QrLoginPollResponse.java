package com.animeplatform.anime_platform.dtos.qr;

import com.animeplatform.anime_platform.services.qr.QrLoginStatus;
import com.fasterxml.jackson.annotation.JsonInclude;

import java.time.OffsetDateTime;

@JsonInclude(JsonInclude.Include.NON_NULL)
public record QrLoginPollResponse<T>(
        QrLoginStatus status,
        T session,
        OffsetDateTime expiresAt
) {
}
