package com.animeplatform.anime_platform.dtos;

public record GenreResponse(
        Long id,
        String name,
        String slug,
        String description
) {
}
