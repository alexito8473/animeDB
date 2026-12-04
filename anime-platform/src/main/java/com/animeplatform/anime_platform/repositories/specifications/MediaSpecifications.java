package com.animeplatform.anime_platform.repositories.specifications;

import com.animeplatform.anime_platform.models.Genre;
import com.animeplatform.anime_platform.models.Media;
import com.animeplatform.anime_platform.models.enums.MediaCategory;
import com.animeplatform.anime_platform.models.enums.MediaFormat;
import com.animeplatform.anime_platform.models.enums.MediaStatus;
import jakarta.persistence.criteria.Join;
import jakarta.persistence.criteria.Predicate;
import org.springframework.data.jpa.domain.Specification;

import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

public final class MediaSpecifications {

    private MediaSpecifications() {
    }

    public static Specification<Media> withFilters(
            String search,
            MediaCategory category,
            MediaFormat format,
            MediaStatus status,
            String genreSlug,
            Integer year,
            Boolean featured
    ) {
        return (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();

            if (search != null && !search.isBlank()) {
                String pattern = "%" + escape(search.trim().toLowerCase(Locale.ROOT)) + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(root.get("title")), pattern, '\\'),
                        cb.like(cb.lower(root.get("originalTitle")), pattern, '\\')
                ));
            }

            if (category != null) {
                predicates.add(cb.equal(root.get("category"), category));
            }

            if (format != null) {
                predicates.add(cb.equal(root.get("format"), format));
            }

            if (status != null) {
                predicates.add(cb.equal(root.get("status"), status));
            }

            if (year != null) {
                predicates.add(cb.equal(root.get("releaseYear"), year));
            }

            if (featured != null) {
                predicates.add(cb.equal(root.get("featured"), featured));
            }

            if (genreSlug != null && !genreSlug.isBlank()) {
                Join<Media, Genre> genres = root.join("genres");
                predicates.add(cb.equal(genres.get("slug"), genreSlug));
                query.distinct(true);
            }

            return cb.and(predicates.toArray(Predicate[]::new));
        };
    }

    private static String escape(String value) {
        return value
                .replace("\\", "\\\\")
                .replace("%", "\\%")
                .replace("_", "\\_");
    }
}
