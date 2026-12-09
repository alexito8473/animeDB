package com.animeplatform.anime_platform.services.slug;

public interface SlugService {
     String uniqueMediaSlug(String value, Long excludedId);
     String uniqueGenreSlug(String value, Long excludedId);
}
