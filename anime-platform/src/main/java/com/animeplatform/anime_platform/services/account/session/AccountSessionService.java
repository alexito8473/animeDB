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

    /**
     * Devuelve la cuenta de la sesión actual aunque tenga pendiente el cambio
     * obligatorio de contraseña. Solo debe usarse para consultar la sesión,
     * cambiar la contraseña o cerrar sesión.
     */
    Account requireAccountAllowingPasswordChange(HttpServletRequest request);

    /**
     * Incrementa la versión de sesión de la cuenta para invalidar todos sus
     * tokens activos (reinicio de contraseña, suspensión, borrado, etc.).
     */
    void invalidateAll(Account account);

    /**
     * Reemite la cookie de sesión actual conservando si era persistente
     * ("recordarme"), normalmente después de cambiar la contraseña.
     */
    void refreshSession(Account account, HttpServletRequest request, HttpServletResponse response);

    void clearSession(HttpServletRequest request, HttpServletResponse response);
}
