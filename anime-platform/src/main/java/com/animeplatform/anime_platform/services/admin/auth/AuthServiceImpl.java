package com.animeplatform.anime_platform.services.admin.auth;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.TooManyRequestsException;
import com.animeplatform.anime_platform.config.exceptions.UnauthorizedException;
import com.animeplatform.anime_platform.dtos.admin.*;
import com.animeplatform.anime_platform.models.AdminPermission;
import com.animeplatform.anime_platform.models.AdminRole;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.repositories.AdminPasswordResetTokenRepository;
import com.animeplatform.anime_platform.repositories.AdminRoleRepository;
import com.animeplatform.anime_platform.repositories.AdminUserRepository;
import com.animeplatform.anime_platform.security.AdminPrincipal;
import com.animeplatform.anime_platform.security.ClientRequestInfo;
import com.animeplatform.anime_platform.security.CurrentAdmin;
import com.animeplatform.anime_platform.services.admin.sessionInvalidation.SessionInvalidationService;
import com.animeplatform.anime_platform.services.admin.adminConfigFile.AdminConfigFileService;
import com.animeplatform.anime_platform.services.admin.adminSetting.AdminSettingsService;
import com.animeplatform.anime_platform.services.admin.audit.AuditService;
import com.animeplatform.anime_platform.services.admin.email.emailOutbox.EmailOutboxService;
import com.animeplatform.anime_platform.services.admin.password.passwordService.PasswordService;
import com.animeplatform.anime_platform.services.admin.rateLimit.RateLimitService;
import com.animeplatform.anime_platform.utils.constants.AuditActions;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.web.authentication.WebAuthenticationDetailsSource;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.session.FindByIndexNameSessionRepository;
import org.springframework.session.security.web.authentication.SpringSessionRememberMeServices;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthServiceImpl implements AuthService{

    private final AdminUserRepository adminUserRepository;
    private final AdminRoleRepository adminRoleRepository;
    private final AdminPasswordResetTokenRepository resetTokenRepository;
    private final AdminSettingsService settingsService;
    private final AdminConfigFileService configFileService;
    private final PasswordService passwordService;
    private final RateLimitService rateLimitService;
    private final SessionInvalidationService sessionInvalidationService;
    private final AuditService auditService;
    private final EmailOutboxService emailOutboxService;

    @Value("${app.public-url:http://localhost:4000}")
    private String publicUrl;

    @Value("${app.security.remember-me.timeout:30d}")
    private Duration rememberMeTimeout;

    // Los intentos fallidos y su auditoría deben persistir aunque el método
    // termine lanzando 401/429. Sin noRollbackFor, la transacción revertía el
    // contador y el bloqueo, dejando la protección anti fuerza bruta inútil.
    @Transactional(noRollbackFor = {UnauthorizedException.class, TooManyRequestsException.class})
    @Override
    public AdminSessionResponse login(
            LoginRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        String identifier = requestBody.username().trim();
        String ip = ClientRequestInfo.ip(request);

        if (!rateLimitService.tryAcquire(
                "login:ip:" + ip,
                LOGIN_IP_LIMIT,
                Duration.ofMinutes(15)
        )) {
            auditService.record(
                    AuditActions.LOGIN_RATE_LIMITED,
                    "ADMIN_USER",
                    null,
                    Map.of("ip", String.valueOf(ip), "username", identifier)
            );
            throw new TooManyRequestsException(
                    "Demasiados intentos desde esta conexión. Espera unos minutos."
            );
        }

        AdminUser admin = adminUserRepository
                .findByUsernameIgnoreCaseOrEmailIgnoreCase(identifier, identifier)
                .orElse(null);

        if (admin == null) {
            auditService.record(
                    AuditActions.LOGIN_FAILED,
                    "ADMIN_USER",
                    null,
                    Map.of("username", identifier, "reason", "cuenta inexistente")
            );
            throw new UnauthorizedException("Usuario o contraseña incorrectos");
        }

        if (!admin.isActive()) {
            auditService.record(
                    admin,
                    AuditActions.LOGIN_FAILED,
                    "ADMIN_USER",
                    String.valueOf(admin.getId()),
                    Map.of("username", admin.getUsername(), "reason", "cuenta desactivada")
            );
            throw new UnauthorizedException("Usuario o contraseña incorrectos");
        }

        OffsetDateTime now = OffsetDateTime.now();
        if (admin.getLockedUntil() != null && admin.getLockedUntil().isAfter(now)) {
            long minutes = Math.max(1, Duration.between(now, admin.getLockedUntil()).toMinutes() + 1);
            auditService.record(
                    admin,
                    AuditActions.LOGIN_LOCKED,
                    "ADMIN_USER",
                    String.valueOf(admin.getId()),
                    Map.of("minutesRemaining", minutes)
            );
            throw new TooManyRequestsException(
                    "La cuenta está bloqueada temporalmente. Inténtalo de nuevo en "
                            + minutes + " minutos."
            );
        }

        if (admin.getLockedUntil() != null) {
            admin.setLockedUntil(null);
            admin.setFailedLoginAttempts(0);
        }

        if (!passwordService.matches(requestBody.password(), admin.getPasswordHash())) {
            int failures = admin.getFailedLoginAttempts() + 1;
            if (failures >= MAX_FAILED_ATTEMPTS) {
                admin.setFailedLoginAttempts(0);
                admin.setLockedUntil(now.plusMinutes(LOCK_MINUTES));
                auditService.record(
                        admin,
                        AuditActions.LOGIN_LOCKED,
                        "ADMIN_USER",
                        String.valueOf(admin.getId()),
                        Map.of("reason", "demasiados intentos", "lockMinutes", LOCK_MINUTES)
                );
            } else {
                admin.setFailedLoginAttempts(failures);
                auditService.record(
                        admin,
                        AuditActions.LOGIN_FAILED,
                        "ADMIN_USER",
                        String.valueOf(admin.getId()),
                        Map.of("attempts", failures)
                );
            }
            adminUserRepository.save(admin);
            throw new UnauthorizedException("Usuario o contraseña incorrectos");
        }

        admin.setFailedLoginAttempts(0);
        admin.setLockedUntil(null);
        admin.setLastLoginAt(now);
        adminUserRepository.save(admin);

        AdminPrincipal principal = toPrincipal(admin);
        establishSession(request, principal);
        rememberSessionIfRequested(requestBody.rememberMe(), request);

        auditService.record(
                admin,
                AuditActions.LOGIN_SUCCESS,
                "ADMIN_USER",
                String.valueOf(admin.getId()),
                Map.of("ip", String.valueOf(ip))
        );

        return toSessionResponse(admin);
    }

    @Transactional
    @Override
    public AdminSessionResponse completeQrLogin(
            Long adminId,
            boolean rememberMe,
            HttpServletRequest request
    ) {
        AdminUser admin = adminUserRepository.findById(adminId)
                .filter(AdminUser::isActive)
                .orElseThrow(() -> new UnauthorizedException(
                        "La cuenta de administrador ya no está activa. Vuelve a iniciar sesión."
                ));

        OffsetDateTime now = OffsetDateTime.now();
        admin.setLastLoginAt(now);
        admin.setFailedLoginAttempts(0);
        admin.setLockedUntil(null);
        adminUserRepository.save(admin);

        AdminPrincipal principal = toPrincipal(admin);
        establishSession(request, principal);
        rememberSessionIfRequested(rememberMe, request);

        auditService.record(
                admin,
                AuditActions.LOGIN_SUCCESS,
                "ADMIN_USER",
                String.valueOf(admin.getId()),
                Map.of(
                        "ip", String.valueOf(ClientRequestInfo.ip(request)),
                        "method", "qr"
                )
        );

        return toSessionResponse(admin);
    }

    @Transactional
    @Override
    public void logout(HttpServletRequest request) {
        CurrentAdmin.find().ifPresent(principal -> auditService.record(
                AuditActions.LOGOUT,
                "ADMIN_USER",
                String.valueOf(principal.id()),
                Map.of("username", principal.username())
        ));
        SecurityContextHolder.clearContext();
        HttpSession session = request.getSession(false);
        if (session != null) {
            session.invalidate();
        }
    }

    @Transactional(readOnly = true)
    @Override
    public AdminSessionResponse me() {
        AdminPrincipal principal = CurrentAdmin.require();
        AdminUser admin = adminUserRepository.findById(principal.id())
                .filter(AdminUser::isActive)
                .orElseThrow(() -> new UnauthorizedException("La sesión ya no es válida"));
        return toSessionResponse(admin);
    }

    @Transactional
    @Override
    public AdminSessionResponse changePassword(
            ChangePasswordRequest requestBody,
            HttpServletRequest request
    ) {
        AdminPrincipal principal = CurrentAdmin.require();
        AdminUser admin = adminUserRepository.findById(principal.id())
                .filter(AdminUser::isActive)
                .orElseThrow(() -> new UnauthorizedException("La sesión ya no es válida"));

        if (!passwordService.matches(requestBody.currentPassword(), admin.getPasswordHash())) {
            throw new BadRequestException("La contraseña actual no es correcta");
        }

        passwordService.validate(requestBody.newPassword(), admin.getUsername(), admin.getEmail());
        if (passwordService.matches(requestBody.newPassword(), admin.getPasswordHash())) {
            throw new BadRequestException("La contraseña nueva debe ser distinta de la actual");
        }

        OffsetDateTime now = OffsetDateTime.now();
        admin.setPasswordHash(passwordService.hash(requestBody.newPassword()));
        admin.setMustChangePassword(false);
        admin.setPasswordChangedAt(now);
        admin.setFailedLoginAttempts(0);
        admin.setLockedUntil(null);
        adminUserRepository.save(admin);

        resetTokenRepository.invalidateAllForAdmin(admin.getId(), now);
        String currentSessionId = request.getSession(false) == null
                ? null
                : request.getSession(false).getId();
        sessionInvalidationService.invalidateAllFor(admin.getUsername(), currentSessionId);

        if (admin.isSuperAdmin()) {
            configFileService.updateSuperAdmin(
                    admin.getUsername(),
                    admin.getEmail(),
                    requestBody.newPassword()
            );
        }

        emailOutboxService.enqueuePasswordChanged(admin);

        auditService.record(
                admin,
                AuditActions.PASSWORD_CHANGED,
                "ADMIN_USER",
                String.valueOf(admin.getId()),
                Map.of("mustChangePassword", false)
        );

        AdminPrincipal refreshed = toPrincipal(admin);
        replaceSessionPrincipal(request, refreshed);

        return toSessionResponse(admin);
    }

    // Igual que en el login: los rechazos del autorregistro se auditan antes de
    // lanzar el 400, así que deben confirmarse en vez de revertirse.
    @Transactional(noRollbackFor = BadRequestException.class)
    @Override
    public OneTimePasswordResponse registerPrimary(
            RegisterPrimaryRequest requestBody,
            HttpServletRequest request
    ) {
        String ip = ClientRequestInfo.ip(request);
        if (!rateLimitService.tryAcquire(
                "register-primary:ip:" + ip,
                PRIMARY_REGISTRATION_IP_LIMIT,
                Duration.ofHours(1)
        )) {
            throw new TooManyRequestsException(
                    "Demasiados intentos de autorregistro. Espera unos minutos."
            );
        }

        boolean completed = settingsService.getBoolean(AdminSettingsService.PRIMARY_COMPLETED, false);
        if (completed || adminUserRepository.existsByRole_Code("ADMIN_PRIMARY")) {
            auditService.record(
                    AuditActions.PRIMARY_REGISTRATION_REJECTED,
                    "ADMIN_USER",
                    null,
                    Map.of("reason", "ya existe un administrador principal")
            );
            throw new BadRequestException(
                    "El autorregistro ya se ha completado. El superadministrador debe crear el reemplazo."
            );
        }

        String storedHash = settingsService.get(AdminSettingsService.PRIMARY_TOKEN_HASH).orElse(null);
        if (storedHash == null || !passwordService.tokenMatches(requestBody.token().trim(), storedHash)) {
            auditService.record(
                    AuditActions.PRIMARY_REGISTRATION_REJECTED,
                    "ADMIN_USER",
                    null,
                    Map.of("reason", "token no válido")
            );
            throw new BadRequestException("El token de autorregistro no es válido");
        }

        String username = requestBody.username().trim();
        String email = requestBody.email().trim().toLowerCase(Locale.ROOT);
        if (adminUserRepository.existsByUsernameIgnoreCase(username)) {
            throw new BadRequestException("Ese nombre de usuario ya está en uso");
        }
        if (adminUserRepository.existsByEmailIgnoreCase(email)) {
            throw new BadRequestException("Ese correo ya está registrado");
        }

        AdminRole primaryRole = adminRoleRepository.findByCode("ADMIN_PRIMARY")
                .orElseThrow(() -> new IllegalStateException("No existe el rol ADMIN_PRIMARY"));

        String generatedPassword = passwordService.generate(20);
        AdminUser admin = new AdminUser();
        admin.setUsername(username);
        admin.setEmail(email);
        admin.setDisplayName(
                requestBody.displayName() == null || requestBody.displayName().isBlank()
                        ? username
                        : requestBody.displayName().trim()
        );
        admin.setPasswordHash(passwordService.hash(generatedPassword));
        admin.setRole(primaryRole);
        admin.setActive(true);
        admin.setMustChangePassword(false);
        admin.setPasswordChangedAt(OffsetDateTime.now());
        admin = adminUserRepository.save(admin);

        settingsService.set(AdminSettingsService.PRIMARY_COMPLETED, "true");
        settingsService.delete(AdminSettingsService.PRIMARY_TOKEN_HASH);
        configFileService.updatePrimaryRegistration(true, null);

        auditService.record(
                admin,
                AuditActions.PRIMARY_REGISTERED,
                "ADMIN_USER",
                String.valueOf(admin.getId()),
                Map.of("username", admin.getUsername())
        );

        emailOutboxService.enqueueWelcome(admin);

        return new OneTimePasswordResponse(toResponse(admin), generatedPassword);
    }

    @Transactional(readOnly = true)
    @Override
    public BootstrapStatusResponse bootstrapStatus() {
        boolean superAdminExists = adminUserRepository.existsByRole_CodeAndActiveTrue("SUPER_ADMIN");
        boolean primaryExists = adminUserRepository.existsByRole_Code("ADMIN_PRIMARY");
        boolean completed = settingsService.getBoolean(AdminSettingsService.PRIMARY_COMPLETED, false);
        boolean tokenConfigured = settingsService.get(AdminSettingsService.PRIMARY_TOKEN_HASH).isPresent();

        return new BootstrapStatusResponse(
                superAdminExists,
                primaryExists || completed,
                !primaryExists && !completed && tokenConfigured
        );
    }

    @Override
    public AdminSessionResponse toSessionResponse(AdminUser admin) {
        return new AdminSessionResponse(
                admin.getId(),
                admin.getUsername(),
                admin.getEmail(),
                admin.getDisplayName(),
                admin.getRole().getCode(),
                admin.getRole().getName(),
                admin.getRole().getLevel(),
                permissions(admin),
                admin.isMustChangePassword(),
                admin.getLastLoginAt()
        );
    }
    @Override
    public AdminResponse toResponse(AdminUser admin) {
        return new AdminResponse(
                admin.getId(),
                admin.getUsername(),
                admin.getEmail(),
                admin.getDisplayName(),
                admin.getRole().getCode(),
                admin.getRole().getName(),
                admin.getRole().getLevel(),
                admin.isActive(),
                admin.isMustChangePassword(),
                admin.getFailedLoginAttempts(),
                admin.getLockedUntil(),
                admin.getLastLoginAt(),
                admin.getCreatedAt()
        );
    }
    @Override
    public AdminPrincipal toPrincipal(AdminUser admin) {
        return new AdminPrincipal(
                admin.getId(),
                admin.getUsername(),
                admin.getEmail(),
                admin.getDisplayName(),
                admin.getRole().getCode(),
                admin.getRole().getLevel(),
                admin.isMustChangePassword(),
                AuthService.passwordVersion(admin),
                permissions(admin)
        );
    }

    private Set<String> permissions(AdminUser admin) {
        return admin.getRole().getPermissions().stream()
                .map(AdminPermission::getCode)
                .collect(Collectors.toUnmodifiableSet());
    }

    private void rememberSessionIfRequested(Boolean rememberMe, HttpServletRequest request) {
        if (!Boolean.TRUE.equals(rememberMe)) {
            return;
        }

        HttpSession session = request.getSession(false);
        if (session == null) {
            return;
        }

        // Spring Session escribe una cookie persistente cuando este atributo está
        // presente. La caducidad real la controla Redis con este mismo intervalo.
        request.setAttribute(SpringSessionRememberMeServices.REMEMBER_ME_LOGIN_ATTR, true);
        session.setMaxInactiveInterval((int) rememberMeTimeout.toSeconds());
    }

    private void establishSession(HttpServletRequest request, AdminPrincipal principal) {
        HttpSession oldSession = request.getSession(false);
        if (oldSession != null) {
            oldSession.invalidate();
        }

        HttpSession session = request.getSession(true);
        SecurityContext context = SecurityContextHolder.createEmptyContext();
        UsernamePasswordAuthenticationToken authentication = new UsernamePasswordAuthenticationToken(
                principal,
                null,
                principal.getAuthorities()
        );
        authentication.setDetails(new WebAuthenticationDetailsSource().buildDetails(request));
        context.setAuthentication(authentication);
        SecurityContextHolder.setContext(context);
        session.setAttribute(
                HttpSessionSecurityContextRepository.SPRING_SECURITY_CONTEXT_KEY,
                context
        );
        session.setAttribute(
                FindByIndexNameSessionRepository.PRINCIPAL_NAME_INDEX_NAME,
                principal.getUsername()
        );
    }

    private void replaceSessionPrincipal(HttpServletRequest request, AdminPrincipal principal) {
        SecurityContext context = SecurityContextHolder.createEmptyContext();
        UsernamePasswordAuthenticationToken authentication = new UsernamePasswordAuthenticationToken(
                principal,
                null,
                principal.getAuthorities()
        );
        context.setAuthentication(authentication);
        SecurityContextHolder.setContext(context);

        HttpSession session = request.getSession(true);
        session.setAttribute(
                HttpSessionSecurityContextRepository.SPRING_SECURITY_CONTEXT_KEY,
                context
        );
        session.setAttribute(
                FindByIndexNameSessionRepository.PRINCIPAL_NAME_INDEX_NAME,
                principal.getUsername()
        );
    }
}

