package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.admin.AdminSessionResponse;
import com.animeplatform.anime_platform.dtos.qr.QrLoginApproveRequest;
import com.animeplatform.anime_platform.dtos.qr.QrLoginApproveResponse;
import com.animeplatform.anime_platform.dtos.qr.QrLoginPollRequest;
import com.animeplatform.anime_platform.dtos.qr.QrLoginPollResponse;
import com.animeplatform.anime_platform.dtos.qr.QrLoginStartRequest;
import com.animeplatform.anime_platform.dtos.qr.QrLoginStartResponse;
import com.animeplatform.anime_platform.security.CurrentAdmin;
import com.animeplatform.anime_platform.services.admin.auth.AuthService;
import com.animeplatform.anime_platform.services.qr.QrLoginKind;
import com.animeplatform.anime_platform.services.qr.QrLoginPollResult;
import com.animeplatform.anime_platform.services.qr.QrLoginService;
import com.animeplatform.anime_platform.services.qr.QrLoginStatus;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.OffsetDateTime;
import java.time.ZoneOffset;

/**
 * Flujo QR para el panel de administración. La sesión resultante es la misma
 * sesión de Spring Security que crea el login con contraseña; el móvil que
 * autoriza debe tener una sesión de administrador válida.
 */
@RestController
@RequestMapping("/api/auth/qr")
@RequiredArgsConstructor
public class QrLoginController {

    private final QrLoginService qrLoginService;
    private final AuthService authService;

    @PostMapping("/start")
    public QrLoginStartResponse start(
            @RequestBody(required = false) QrLoginStartRequest requestBody
    ) {
        boolean rememberMe = requestBody != null && Boolean.TRUE.equals(requestBody.rememberMe());
        return qrLoginService.start(QrLoginKind.ADMIN, rememberMe);
    }

    @PostMapping("/approve")
    public QrLoginApproveResponse approve(
            @Valid @RequestBody QrLoginApproveRequest requestBody
    ) {
        Long adminId = CurrentAdmin.require().id();
        return qrLoginService.approve(QrLoginKind.ADMIN, requestBody.qr(), adminId);
    }

    @PostMapping("/poll")
    public QrLoginPollResponse<AdminSessionResponse> poll(
            @Valid @RequestBody QrLoginPollRequest requestBody,
            HttpServletRequest request
    ) {
        QrLoginPollResult result = qrLoginService.claim(
                QrLoginKind.ADMIN,
                requestBody.ticket(),
                requestBody.claimToken()
        );
        OffsetDateTime expiresAt = OffsetDateTime.ofInstant(result.expiresAt(), ZoneOffset.UTC);
        if (result.status() != QrLoginStatus.CONFIRMED) {
            return new QrLoginPollResponse<>(result.status(), null, expiresAt);
        }

        AdminSessionResponse session = authService.completeQrLogin(
                result.principalId(),
                result.rememberMe(),
                request
        );
        return new QrLoginPollResponse<>(QrLoginStatus.CONFIRMED, session, expiresAt);
    }
}
