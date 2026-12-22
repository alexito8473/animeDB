package com.animeplatform.anime_platform.dtos.admin;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record AdminProfileUpdateRequest(
        Long id,

        @NotBlank(message = "El nombre del perfil es obligatorio")
        @Size(max = 80, message = "El nombre del perfil es demasiado largo")
        String name,

        Boolean kids,

        Integer maxAge,

        @Size(max = 10, message = "El idioma es demasiado largo")
        String language
) {
}
