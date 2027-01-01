package com.animeplatform.anime_platform.controllers.account;

import com.animeplatform.anime_platform.dtos.account.AccountSessionResponse;
import com.animeplatform.anime_platform.dtos.qr.QrLoginApproveRequest;
import com.animeplatform.anime_platform.dtos.qr.QrLoginApproveResponse;
import com.animeplatform.anime_platform.dtos.qr.QrLoginPollRequest;
import com.animeplatform.anime_platform.dtos.qr.QrLoginPollResponse;
import com.animeplatform.anime_platform.dtos.qr.QrLoginStartRequest;
import com.animeplatform.anime_platform.dtos.qr.QrLoginStartResponse;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.services.account.auth.AccountAuthService;
import com.animeplatform.anime_platform.services.account.session.AccountSessionService;
import com.animeplatform.anime_platform.services.qr.QrLoginKind;
import com.animeplatform.anime_platform.services.qr.QrLoginPollResult;
import com.animeplatform.anime_platform.services.qr.QrLoginService;
import com.animeplatform.anime_platform.services.qr.QrLoginStatus;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.time.OffsetDateTime;
import java.time.ZoneOffset;

/**
 * Flujo QR de la cuenta pública:
 * <ol>
 *   <li>El dispositivo que muestra el QR llama a {@code /start} y consulta
 *       {@code /poll} hasta que un móvil autoriza el código.</li>
 *   <li>El móvil con sesión iniciada envía el QR escaneado a
 *       {@code /approve}.</li>
 *   <li>El siguiente {@code /poll} crea la cookie de sesión en el dispositivo
 *       que mostraba el QR.</li>
 * </ol>
 */
@RestController
@RequestMapping("/api/account/auth/qr")
@RequiredArgsConstructor
public class AccountQrLoginController {

    private final QrLoginService qrLoginService;
    private final AccountSessionService sessionService;
    private final AccountAuthService authService;

    @PostMapping("/start")
    public QrLoginStartResponse start(
            @RequestBody(required = false) QrLoginStartRequest requestBody
    ) {
        boolean rememberMe = requestBody != null && Boolean.TRUE.equals(requestBody.rememberMe());
        return qrLoginService.start(QrLoginKind.ACCOUNT, rememberMe);
    }

    @PostMapping("/approve")
    public QrLoginApproveResponse approve(
            @Valid @RequestBody QrLoginApproveRequest requestBody,
            HttpServletRequest request
    ) {
        Account account = sessionService.requireAccount(request);
        return qrLoginService.approve(QrLoginKind.ACCOUNT, requestBody.qr(), account.getId());
    }

    @PostMapping("/poll")
    public QrLoginPollResponse<AccountSessionResponse> poll(
            @Valid @RequestBody QrLoginPollRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        QrLoginPollResult result = qrLoginService.claim(
                QrLoginKind.ACCOUNT,
                requestBody.ticket(),
                requestBody.claimToken()
        );
        OffsetDateTime expiresAt = OffsetDateTime.ofInstant(result.expiresAt(), ZoneOffset.UTC);
        if (result.status() != QrLoginStatus.CONFIRMED) {
            return new QrLoginPollResponse<>(result.status(), null, expiresAt);
        }

        AccountSessionResponse session = authService.completeQrLogin(
                result.principalId(),
                result.rememberMe(),
                request,
                response
        );
        return new QrLoginPollResponse<>(QrLoginStatus.CONFIRMED, session, expiresAt);
    }
}
