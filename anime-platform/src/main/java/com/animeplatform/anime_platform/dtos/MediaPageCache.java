package com.animeplatform.anime_platform.dtos;

import java.util.List;

/**
 * Representación cacheable de una página del catálogo. Evita serializar
 * {@code PageImpl} en Redis (con tipos de Spring Data) y mantiene el contrato
 * JSON de {@code Page} al reconstruir la respuesta.
 */
public record MediaPageCache(
        List<MediaSummaryResponse> content,
        long totalElements
) {
}
