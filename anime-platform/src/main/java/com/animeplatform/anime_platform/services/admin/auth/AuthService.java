package com.animeplatform.anime_platform.services.admin.auth;

import com.animeplatform.anime_platform.dtos.admin.AdminResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminSessionResponse;
import com.animeplatform.anime_platform.dtos.admin.BootstrapStatusResponse;
import com.animeplatform.anime_platform.dtos.admin.ChangePasswordRequest;
import com.animeplatform.anime_platform.dtos.admin.LoginRequest;
import com.animeplatform.anime_platform.dtos.admin.OneTimePasswordResponse;
import com.animeplatform.anime_platform.dtos.admin.RegisterPrimaryRequest;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.security.AdminPrincipal;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
public interface AuthService {

    int  MAX_FAILED_ATTEMPTS = 5;
    int LOCK_MINUTES = 15;
    int LOGIN_IP_LIMIT = 30;
    int PRIMARY_REGISTRATION_IP_LIMIT = 10;

    AdminSessionResponse login(
            LoginRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    );

    AdminSessionResponse completeQrLogin(
            Long adminId,
            boolean rememberMe,
            HttpServletRequest request
    );

    void logout(HttpServletRequest request);
    AdminSessionResponse me();

    AdminSessionResponse changePassword(
            ChangePasswordRequest requestBody,
            HttpServletRequest request
    );

    OneTimePasswordResponse registerPrimary(
            RegisterPrimaryRequest requestBody,
            HttpServletRequest request
    );

    BootstrapStatusResponse bootstrapStatus();
    AdminSessionResponse toSessionResponse(AdminUser admin);
    AdminResponse toResponse(AdminUser admin);
    AdminPrincipal toPrincipal(AdminUser admin);
    static long passwordVersion(AdminUser admin) {
        return admin.getPasswordChangedAt() == null
                ? 0L
                : admin.getPasswordChangedAt().toInstant().toEpochMilli();
    }
}
