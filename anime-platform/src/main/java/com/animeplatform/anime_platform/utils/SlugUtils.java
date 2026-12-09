package com.animeplatform.anime_platform.utils;

import lombok.NoArgsConstructor;

import java.text.Normalizer;
import java.util.Locale;
@NoArgsConstructor
public final class SlugUtils {

    public static String slugify(String value) {
        if (value == null) {
            return "";
        }

        String normalized = Normalizer.normalize(value, Normalizer.Form.NFD)
                .replaceAll("\\p{M}+", "")
                .toLowerCase(Locale.ROOT);

        return normalized
                .replaceAll("[^a-z0-9]+", "-")
                .replaceAll("^-+", "")
                .replaceAll("-+$", "");
    }
}
