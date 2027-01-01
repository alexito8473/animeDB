package com.animeplatform.anime_platform.security;

import com.animeplatform.anime_platform.models.AdminPermission;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.repositories.AdminUserRepository;
import com.animeplatform.anime_platform.services.admin.auth.AuthService;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.session.FindByIndexNameSessionRepository;
import org.springframework.web.filter.OncePerRequestFilter;

import java.io.IOException;
import java.util.Set;
import java.util.stream.Collectors;

/**
 * Refresca rol, permisos y estado del administrador en cada petición sensible.
 * Así, si un superior cambia el rol o desactiva una cuenta, el cambio se aplica
 * de inmediato sin esperar a que caduque la sesión.
 */
public class AdminSessionRefreshFilter extends OncePerRequestFilter {

    private final AdminUserRepository adminUserRepository;

    public AdminSessionRefreshFilter(AdminUserRepository adminUserRepository) {
        this.adminUserRepository = adminUserRepository;
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain
    ) throws ServletException, IOException {
        String path = request.getRequestURI().substring(request.getContextPath().length());
        boolean sensitive = path.startsWith("/api/admin")
                || path.equals("/api/auth/me")
                || path.equals("/api/auth/change-password")
                || path.equals("/api/auth/qr/approve");

        if (!sensitive) {
            filterChain.doFilter(request, response);
            return;
        }

        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        if (authentication == null || !(authentication.getPrincipal() instanceof AdminPrincipal principal)) {
            filterChain.doFilter(request, response);
            return;
        }

        AdminUser user = adminUserRepository.findById(principal.id()).orElse(null);
        if (user == null || !user.isActive()) {
            SecurityContextHolder.clearContext();
            HttpSession session = request.getSession(false);
            if (session != null) {
                session.invalidate();
            }
            JsonSecurityHandlers.write(
                    response,
                    401,
                    "Sesión no válida",
                    "La cuenta ya no está activa. Vuelve a iniciar sesión."
            );
            return;
        }

        Set<String> permissions = user.getRole().getPermissions().stream()
                .map(AdminPermission::getCode)
                .collect(Collectors.toUnmodifiableSet());

        long currentPasswordVersion = AuthService.passwordVersion(user);
        if (currentPasswordVersion != principal.passwordVersion()) {
            SecurityContextHolder.clearContext();
            HttpSession session = request.getSession(false);
            if (session != null) {
                session.invalidate();
            }
            JsonSecurityHandlers.write(
                    response,
                    401,
                    "Sesión no válida",
                    "La contraseña ha cambiado. Vuelve a iniciar sesión."
            );
            return;
        }

        AdminPrincipal refreshed = new AdminPrincipal(
                user.getId(),
                user.getUsername(),
                user.getEmail(),
                user.getDisplayName(),
                user.getRole().getCode(),
                user.getRole().getLevel(),
                user.isMustChangePassword(),
                currentPasswordVersion,
                permissions
        );

        HttpSession session = request.getSession(false);
        if (session != null) {
            session.setAttribute(
                    FindByIndexNameSessionRepository.PRINCIPAL_NAME_INDEX_NAME,
                    refreshed.getUsername()
            );
        }

        if (!refreshed.equals(principal)) {
            UsernamePasswordAuthenticationToken updated = new UsernamePasswordAuthenticationToken(
                    refreshed,
                    null,
                    refreshed.getAuthorities()
            );
            updated.setDetails(authentication.getDetails());
            SecurityContext context = SecurityContextHolder.createEmptyContext();
            context.setAuthentication(updated);
            SecurityContextHolder.setContext(context);

            if (session != null) {
                session.setAttribute(HttpSessionSecurityContextRepository.SPRING_SECURITY_CONTEXT_KEY, context);
            }
        }

        filterChain.doFilter(request, response);
    }
}
