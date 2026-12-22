package com.animeplatform.anime_platform.dtos.admin;

import jakarta.validation.constraints.NotNull;

public record AdminAccountForcePasswordChangeRequest(
        @NotNull(message = "Debes indicar si se exige el cambio de contraseña")
        Boolean mustChangePassword
) {
}
