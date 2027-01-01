package com.animeplatform.anime_platform.services.account.auth;

import com.animeplatform.anime_platform.dtos.account.AccountChangePasswordRequest;
import com.animeplatform.anime_platform.dtos.account.AccountLoginRequest;
import com.animeplatform.anime_platform.dtos.account.AccountRegisterRequest;
import com.animeplatform.anime_platform.dtos.account.AccountSessionResponse;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

public interface AccountAuthService {

    AccountSessionResponse register(
            AccountRegisterRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    );

    AccountSessionResponse login(
            AccountLoginRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    );

    AccountSessionResponse completeQrLogin(
            Long accountId,
            boolean rememberMe,
            HttpServletRequest request,
            HttpServletResponse response
    );

    AccountSessionResponse me(HttpServletRequest request);

    AccountSessionResponse changePassword(
            AccountChangePasswordRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    );

    void logout(HttpServletRequest request, HttpServletResponse response);
}
