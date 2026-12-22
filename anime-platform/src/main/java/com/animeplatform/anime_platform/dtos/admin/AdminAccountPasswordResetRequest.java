package com.animeplatform.anime_platform.dtos.admin;

import jakarta.validation.constraints.Size;

public record AdminAccountPasswordResetRequest(
        String mode,

        @Size(max = 128, message = "La contraseña no puede superar los 128 caracteres")
        String password,

        boolean mustChangePassword
) {
}
