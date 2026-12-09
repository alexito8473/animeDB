package com.animeplatform.anime_platform.services.slug;

import com.animeplatform.anime_platform.repositories.GenreRepository;
import com.animeplatform.anime_platform.repositories.MediaRepository;
import com.animeplatform.anime_platform.utils.SlugUtils;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@RequiredArgsConstructor
public class SlugServiceImpl implements SlugService{

    private final MediaRepository mediaRepository;
    private final GenreRepository genreRepository;

    @Transactional(readOnly = true)
    public String uniqueMediaSlug(String value, Long excludedId) {
        String base = baseSlug(value, "titulo");
        if (excludedId == null) {
            return firstAvailable(base, mediaRepository::existsBySlug);
        }
        return firstAvailable(base, slug -> mediaRepository.existsBySlugAndIdNot(slug, excludedId));
    }

    @Transactional(readOnly = true)
    public String uniqueGenreSlug(String value, Long excludedId) {
        String base = baseSlug(value, "genero");
        if (excludedId == null) {
            return firstAvailable(base, genreRepository::existsBySlug);
        }
        return firstAvailable(base, slug -> genreRepository.existsBySlugAndIdNot(slug, excludedId));
    }

    private String baseSlug(String value, String fallback) {
        String slug = SlugUtils.slugify(value);
        return slug.isBlank() ? fallback : slug;
    }

    private String firstAvailable(String base, java.util.function.Predicate<String> exists) {
        if (!exists.test(base)) {
            return base;
        }

        for (int suffix = 2; suffix < 10_000; suffix++) {
            String candidate = base + "-" + suffix;
            if (!exists.test(candidate)) {
                return candidate;
            }
        }

        throw new IllegalStateException("No se pudo generar un slug único para: " + base);
    }
}
