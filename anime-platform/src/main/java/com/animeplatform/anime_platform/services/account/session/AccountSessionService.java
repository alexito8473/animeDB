package com.animeplatform.anime_platform.services.account.session;

import com.animeplatform.anime_platform.models.Account;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

import java.util.Optional;

public interface AccountSessionService {

    void createSession(
            Account account,
            boolean rememberMe,
            HttpServletRequest request,
            HttpServletResponse response
    );

    Optional<Account> resolve(HttpServletRequest request);

    Account requireAccount(HttpServletRequest request);

    void clearSession(HttpServletRequest request, HttpServletResponse response);
}
