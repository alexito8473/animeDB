package com.animeplatform.anime_platform.dtos.account;

import jakarta.validation.constraints.NotNull;

public record WatchedRequest(
        @NotNull(message = "Indica si el contenido está visto")
        Boolean watched
) {
}
