package com.animeplatform.anime_platform.security;

import com.animeplatform.anime_platform.config.exceptions.UnauthorizedException;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

import java.util.Optional;

public final class CurrentAdmin {

    private CurrentAdmin() {
    }

    public static Optional<AdminPrincipal> find() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication != null && authentication.getPrincipal() instanceof AdminPrincipal principal) {
            return Optional.of(principal);
        }
        return Optional.empty();
    }

    public static AdminPrincipal require() {
        return find().orElseThrow(() -> new UnauthorizedException("Debes iniciar sesión"));
    }

    public static boolean hasPermission(String permission) {
        return find().map(principal -> principal.permissions().contains(permission)).orElse(false);
    }
}
