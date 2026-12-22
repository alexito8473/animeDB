package com.animeplatform.anime_platform.dtos.account;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record AccountChangePasswordRequest(
        @NotBlank(message = "La contraseña actual es obligatoria")
        @Size(max = 200, message = "La contraseña actual es demasiado larga")
        String currentPassword,

        @NotBlank(message = "La contraseña nueva es obligatoria")
        @Size(min = 12, max = 128, message = "La contraseña debe tener entre 12 y 128 caracteres")
        String newPassword
) {
}
