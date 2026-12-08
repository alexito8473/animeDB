package com.animeplatform.anime_platform.dtos.admin;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record ResetPasswordRequest(
        @NotBlank(message = "El token es obligatorio")
        String token,

        @NotBlank(message = "La contraseña nueva es obligatoria")
        @Size(max = 200, message = "La contraseña nueva es demasiado larga")
        String newPassword
) {
}
