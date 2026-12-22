package com.animeplatform.anime_platform.controllers.account;

import com.animeplatform.anime_platform.dtos.account.AccountChangePasswordRequest;
import com.animeplatform.anime_platform.dtos.account.AccountLoginRequest;
import com.animeplatform.anime_platform.dtos.account.AccountMessageResponse;
import com.animeplatform.anime_platform.dtos.account.AccountRegisterRequest;
import com.animeplatform.anime_platform.dtos.account.AccountSessionResponse;
import com.animeplatform.anime_platform.services.account.auth.AccountAuthService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/account/auth")
@RequiredArgsConstructor
public class AccountAuthController {

    private final AccountAuthService authService;

    @PostMapping("/register")
    public AccountSessionResponse register(
            @Valid @RequestBody AccountRegisterRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        return authService.register(requestBody, request, response);
    }

    @PostMapping("/login")
    public AccountSessionResponse login(
            @Valid @RequestBody AccountLoginRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        return authService.login(requestBody, request, response);
    }

    @GetMapping("/me")
    public AccountSessionResponse me(HttpServletRequest request) {
        return authService.me(request);
    }

    @PostMapping("/change-password")
    public AccountSessionResponse changePassword(
            @Valid @RequestBody AccountChangePasswordRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        return authService.changePassword(requestBody, request, response);
    }

    @PostMapping("/logout")
    public AccountMessageResponse logout(
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        authService.logout(request, response);
        return new AccountMessageResponse("Sesión cerrada correctamente");
    }
}
