package com.animeplatform.anime_platform.dtos.qr;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record QrLoginApproveRequest(
        @NotBlank(message = "El código QR es obligatorio")
        @Size(max = 2048, message = "El código QR no es válido")
        String qr
) {
}
