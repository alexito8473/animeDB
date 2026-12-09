package com.animeplatform.anime_platform.dtos.account;

import jakarta.validation.constraints.AssertTrue;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

public record AccountProgressRequest(
        @Positive(message = "El título no es válido")
        Long mediaId,

        @Positive(message = "El episodio no es válido")
        Long episodeId,

        @NotNull(message = "La posición es obligatoria")
        @Min(value = 0, message = "La posición no puede ser negativa")
        Integer positionSeconds,

        @Positive(message = "La duración debe ser mayor que cero")
        Integer durationSeconds,

        Boolean completed
) {

    @AssertTrue(message = "Debes indicar mediaId o episodeId, pero no ambos")
    public boolean isTargetValid() {
        return (mediaId == null) != (episodeId == null);
    }
}
