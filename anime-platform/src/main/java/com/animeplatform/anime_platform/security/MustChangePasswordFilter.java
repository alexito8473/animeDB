package com.animeplatform.anime_platform.security;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;

/**
 * Mientras un administrador tenga marcado "debe cambiar contraseña", solo puede
 * usar el cambio de contraseña, consultar su sesión y cerrar sesión.
 */
public class MustChangePasswordFilter extends OncePerRequestFilter {

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain
    ) throws ServletException, IOException {
        String path = request.getRequestURI().substring(request.getContextPath().length());

        if (!path.startsWith("/api/admin")) {
            filterChain.doFilter(request, response);
            return;
        }

        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication != null
                && authentication.getPrincipal() instanceof AdminPrincipal principal
                && principal.mustChangePassword()) {
            JsonSecurityHandlers.write(
                    response,
                    403,
                    "Cambio de contraseña obligatorio",
                    "Debes cambiar tu contraseña antes de continuar"
            );
            return;
        }

        filterChain.doFilter(request, response);
    }
}
