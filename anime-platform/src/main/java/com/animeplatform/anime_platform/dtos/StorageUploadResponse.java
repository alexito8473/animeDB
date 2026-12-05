package com.animeplatform.anime_platform.dtos;

public record StorageUploadResponse(
        String name,
        String path,
        long size,
        String mimeType
) {
}
