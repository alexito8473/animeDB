package com.animeplatform.anime_platform.dtos.qr;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record QrLoginPollRequest(
        @NotBlank(message = "El ticket es obligatorio")
        @Size(max = 128, message = "El ticket no es válido")
        String ticket,
        @NotBlank(message = "El token de consulta es obligatorio")
        @Size(max = 256, message = "El token de consulta no es válido")
        String claimToken
) {
}
