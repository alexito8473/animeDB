package com.animeplatform.anime_platform.dtos.account;

import jakarta.validation.constraints.NotNull;

public record FavoriteRequest(
        @NotNull(message = "Indica si el título es favorito")
        Boolean favorite
) {
}
