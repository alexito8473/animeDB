package com.animeplatform.anime_platform.dtos.admin;

import java.time.OffsetDateTime;

public record AuditLogResponse(
        Long id,
        String actorUsername,
        String action,
        String targetType,
        String targetId,
        String details,
        String ipAddress,
        String userAgent,
        OffsetDateTime createdAt
) {
}
