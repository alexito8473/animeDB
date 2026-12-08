package com.animeplatform.anime_platform.dtos.admin;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record LoginRequest(
        @NotBlank(message = "El usuario es obligatorio")
        @Size(max = 255, message = "El usuario es demasiado largo")
        String username,

        @NotBlank(message = "La contraseña es obligatoria")
        @Size(max = 200, message = "La contraseña es demasiado larga")
        String password,

        // Opcional para no romper a los clientes que aún no envían la casilla.
        Boolean rememberMe
) {
}
