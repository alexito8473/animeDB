package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.admin.AdminSessionResponse;
import com.animeplatform.anime_platform.dtos.admin.BootstrapStatusResponse;
import com.animeplatform.anime_platform.dtos.admin.ChangePasswordRequest;
import com.animeplatform.anime_platform.dtos.admin.CsrfResponse;
import com.animeplatform.anime_platform.dtos.admin.ForgotPasswordRequest;
import com.animeplatform.anime_platform.dtos.admin.LoginRequest;
import com.animeplatform.anime_platform.dtos.admin.MessageResponse;
import com.animeplatform.anime_platform.dtos.admin.OneTimePasswordResponse;
import com.animeplatform.anime_platform.dtos.admin.RegisterPrimaryRequest;
import com.animeplatform.anime_platform.dtos.admin.ResetPasswordRequest;
import com.animeplatform.anime_platform.security.ClientRequestInfo;
import com.animeplatform.anime_platform.services.admin.auth.AuthService;
import com.animeplatform.anime_platform.services.admin.password.passwordReset.PasswordResetService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.security.web.csrf.CsrfToken;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;
    private final PasswordResetService passwordResetService;

    @GetMapping("/csrf")
    public CsrfResponse csrf(CsrfToken csrfToken) {
        return new CsrfResponse(csrfToken.getToken(), csrfToken.getHeaderName());
    }

    @GetMapping("/bootstrap-status")
    public BootstrapStatusResponse bootstrapStatus() {
        return authService.bootstrapStatus();
    }

    @PostMapping("/login")
    public AdminSessionResponse login(
            @Valid @RequestBody LoginRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        return authService.login(requestBody, request, response);
    }

    @PostMapping("/logout")
    public MessageResponse logout(HttpServletRequest request) {
        authService.logout(request);
        return new MessageResponse("Sesión cerrada correctamente");
    }

    @GetMapping("/me")
    public AdminSessionResponse me() {
        return authService.me();
    }

    @PostMapping("/change-password")
    public AdminSessionResponse changePassword(
            @Valid @RequestBody ChangePasswordRequest requestBody,
            HttpServletRequest request
    ) {
        return authService.changePassword(requestBody, request);
    }

    @PostMapping("/register-primary")
    public OneTimePasswordResponse registerPrimary(
            @Valid @RequestBody RegisterPrimaryRequest requestBody,
            HttpServletRequest request
    ) {
        return authService.registerPrimary(requestBody, request);
    }

    @PostMapping("/forgot-password")
    public MessageResponse forgotPassword(
            @Valid @RequestBody ForgotPasswordRequest requestBody,
            HttpServletRequest request
    ) {
        passwordResetService.requestReset(requestBody.email(), ClientRequestInfo.ip(request));
        return new MessageResponse(
                "Si ese correo pertenece a una cuenta de administrador, recibirás un enlace en unos instantes."
        );
    }

    @PostMapping("/reset-password")
    public MessageResponse resetPassword(@Valid @RequestBody ResetPasswordRequest requestBody) {
        passwordResetService.resetPassword(requestBody.token(), requestBody.newPassword());
        return new MessageResponse("Contraseña actualizada. Ya puedes iniciar sesión.");
    }
}
