package com.animeplatform.anime_platform.dtos.admin;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Size;

public record UpdateAdminRequest(
        @Email(message = "El correo no tiene un formato válido")
        @Size(max = 255, message = "El correo es demasiado largo")
        String email,

        @Size(max = 120, message = "El nombre es demasiado largo")
        String displayName,

        String roleCode,

        Boolean active,

        Boolean mustChangePassword
) {
}
