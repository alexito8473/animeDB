package com.animeplatform.anime_platform.services.admin.admin;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.ForbiddenException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.dtos.admin.*;
import com.animeplatform.anime_platform.dtos.admin.configFile.BootstrapConfig;
import com.animeplatform.anime_platform.models.AdminRole;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.repositories.AdminPasswordResetTokenRepository;
import com.animeplatform.anime_platform.repositories.AdminRoleRepository;
import com.animeplatform.anime_platform.repositories.AdminUserRepository;
import com.animeplatform.anime_platform.security.AdminPrincipal;
import com.animeplatform.anime_platform.security.CurrentAdmin;
import com.animeplatform.anime_platform.services.admin.sessionInvalidation.SessionInvalidationService;
import com.animeplatform.anime_platform.services.admin.adminConfigFile.AdminConfigFileService;
import com.animeplatform.anime_platform.services.admin.adminSetting.AdminSettingsService;
import com.animeplatform.anime_platform.services.admin.audit.AuditService;
import com.animeplatform.anime_platform.services.admin.auth.AuthService;
import com.animeplatform.anime_platform.services.admin.email.emailOutbox.EmailOutboxService;
import com.animeplatform.anime_platform.services.admin.password.passwordService.PasswordService;
import com.animeplatform.anime_platform.utils.constants.AuditActions;
import jakarta.persistence.criteria.Predicate;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.OffsetDateTime;
import java.util.*;

@Service
@RequiredArgsConstructor
public class AdminServiceImpl implements AdminService {

    private final AdminUserRepository adminUserRepository;
    private final AdminRoleRepository adminRoleRepository;
    private final AdminPasswordResetTokenRepository resetTokenRepository;
    private final PasswordService passwordService;
    private final SessionInvalidationService sessionInvalidationService;
    private final AuditService auditService;
    private final EmailOutboxService emailOutboxService;
    private final AdminConfigFileService configFileService;
    private final AdminSettingsService settingsService;
    private final AuthService authService;

    @Transactional(readOnly = true)
    @Override
    public Page<AdminResponse> list(String search, String roleCode, Boolean active, Pageable pageable) {
        Specification<AdminUser> specification = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            if (search != null && !search.isBlank()) {
                String like = "%" + search.trim().toLowerCase(Locale.ROOT) + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(root.get("username")), like),
                        cb.like(cb.lower(root.get("email")), like),
                        cb.like(cb.lower(root.get("displayName")), like)
                ));
            }
            if (roleCode != null && !roleCode.isBlank()) {
                predicates.add(cb.equal(root.get("role").get("code"), roleCode));
            }
            if (active != null) {
                predicates.add(cb.equal(root.get("active"), active));
            }
            return cb.and(predicates.toArray(Predicate[]::new));
        };

        return adminUserRepository.findAll(specification, pageable).map(authService::toResponse);
    }

    @Transactional(readOnly = true)
    @Override
    public AdminResponse get(Long id) {
        return authService.toResponse(requireAdmin(id));
    }

    @Transactional(readOnly = true)
    @Override
    public List<RoleResponse> assignableRoles() {
        AdminPrincipal actor = CurrentAdmin.require();
        return adminRoleRepository.findAllByOrderByLevelDesc().stream()
                .filter(role -> !SUPER_ADMIN.equals(role.getCode()))
                .filter(role -> role.getLevel() < actor.roleLevel())
                .map(role -> new RoleResponse(
                        role.getCode(),
                        role.getName(),
                        role.getLevel(),
                        role.getDescription()
                ))
                .toList();
    }

    @Transactional
    @Override
    public OneTimePasswordResponse create(CreateAdminRequest request) {
        AdminPrincipal actor = CurrentAdmin.require();
        AdminRole targetRole = adminRoleRepository.findByCode(request.roleCode())
                .orElseThrow(() -> new BadRequestException("El rol indicado no existe"));

        validateAssignableRole(actor, targetRole, null);

        String username = request.username().trim();
        String email = request.email().trim().toLowerCase(Locale.ROOT);
        if (adminUserRepository.existsByUsernameIgnoreCase(username)) {
            throw new ConflictException("Ese nombre de usuario ya está en uso");
        }
        if (adminUserRepository.existsByEmailIgnoreCase(email)) {
            throw new ConflictException("Ese correo ya está registrado");
        }

        String generatedPassword = passwordService.generate(20);

        AdminUser admin = new AdminUser();
        admin.setUsername(username);
        admin.setEmail(email);
        admin.setDisplayName(
                request.displayName() == null || request.displayName().isBlank()
                        ? username
                        : request.displayName().trim()
        );
        admin.setPasswordHash(passwordService.hash(generatedPassword));
        admin.setRole(targetRole);
        admin.setActive(true);
        admin.setMustChangePassword(request.mustChangePassword());
        admin.setPasswordChangedAt(OffsetDateTime.now());
        admin = adminUserRepository.save(admin);

        if (ADMIN_PRIMARY.equals(targetRole.getCode())) {
            // Aunque el primary se cree desde el panel (por ejemplo, para
            // reemplazar uno desactivado), el autorregistro queda cerrado.
            closePrimaryRegistration();
        }

        Map<String, Object> details = new LinkedHashMap<>();
        details.put("username", admin.getUsername());
        details.put("role", targetRole.getCode());
        details.put("mustChangePassword", admin.isMustChangePassword());
        auditService.record(
                AuditActions.ADMIN_CREATED,
                "ADMIN_USER",
                String.valueOf(admin.getId()),
                details
        );

        emailOutboxService.enqueueWelcome(admin);

        return new OneTimePasswordResponse(authService.toResponse(admin), generatedPassword);
    }

    @Transactional
    @Override
    public AdminResponse update(Long id, UpdateAdminRequest request) {
        AdminPrincipal actor = CurrentAdmin.require();
        AdminUser target = requireAdmin(id);

        boolean self = Objects.equals(actor.id(), target.getId());
        if (target.isSuperAdmin() && !self) {
            throw new ForbiddenException("El superadministrador solo puede modificarse a sí mismo");
        }

        AdminRole currentRole = target.getRole();
        AdminRole newRole = currentRole;
        boolean roleChanging = request.roleCode() != null
                && !request.roleCode().isBlank()
                && !request.roleCode().equals(currentRole.getCode());

        if (self) {
            if (roleChanging) {
                throw new ForbiddenException("No puedes cambiarte el rol a ti mismo");
            }
            if (Boolean.FALSE.equals(request.active())) {
                throw new ForbiddenException("No puedes desactivar tu propia cuenta");
            }
            if (request.mustChangePassword() != null) {
                throw new ForbiddenException(
                        "El cambio obligatorio de contraseña solo lo puede gestionar un superior"
                );
            }
        }

        if (!self) {
            if (target.getRole().getLevel() >= actor.roleLevel()) {
                throw new ForbiddenException("No puedes gestionar una cuenta de tu mismo nivel o superior");
            }
        }

        Map<String, Object> details = new LinkedHashMap<>();

        if (roleChanging) {
            newRole = adminRoleRepository.findByCode(request.roleCode())
                    .orElseThrow(() -> new BadRequestException("El rol indicado no existe"));
            validateAssignableRole(actor, newRole, target);
            details.put("roleFrom", currentRole.getCode());
            details.put("roleTo", newRole.getCode());
            target.setRole(newRole);
        }

        if (request.email() != null && !request.email().isBlank()) {
            String email = request.email().trim().toLowerCase(Locale.ROOT);
            if (!email.equalsIgnoreCase(target.getEmail())) {
                if (adminUserRepository.findByEmailIgnoreCase(email)
                        .filter(other -> !other.getId().equals(target.getId()))
                        .isPresent()) {
                    throw new ConflictException("Ese correo ya está registrado");
                }
                details.put("emailFrom", target.getEmail());
                details.put("emailTo", email);
                target.setEmail(email);
                // Un enlace pendiente enviado al correo anterior ya no debe servir.
                resetTokenRepository.invalidateAllForAdmin(target.getId(), OffsetDateTime.now());
            }
        }

        if (request.displayName() != null) {
            String displayName = request.displayName().trim();
            if (!displayName.equals(target.getDisplayName())) {
                details.put("displayName", displayName);
                target.setDisplayName(displayName.isEmpty() ? null : displayName);
            }
        }

        boolean activeChanging = request.active() != null && request.active() != target.isActive();
        if (activeChanging) {
            if (request.active()) {
                target.setActive(true);
            } else {
                target.setActive(false);
                target.setLockedUntil(null);
                target.setFailedLoginAttempts(0);
            }
            details.put("active", request.active());
        }

        if (!self && request.mustChangePassword() != null
                && request.mustChangePassword() != target.isMustChangePassword()) {
            target.setMustChangePassword(request.mustChangePassword());
            details.put("mustChangePassword", request.mustChangePassword());
        }

        adminUserRepository.save(target);

        if (target.isSuperAdmin() && details.containsKey("emailTo")) {
            syncSuperAdminConfig(target);
        }

        if (activeChanging && !target.isActive()) {
            resetTokenRepository.invalidateAllForAdmin(target.getId(), OffsetDateTime.now());
            sessionInvalidationService.invalidateAllFor(target.getUsername(), null);
            auditService.record(
                    AuditActions.ADMIN_DEACTIVATED,
                    "ADMIN_USER",
                    String.valueOf(target.getId()),
                    Map.of("username", target.getUsername())
            );
        } else if (activeChanging) {
            auditService.record(
                    AuditActions.ADMIN_ACTIVATED,
                    "ADMIN_USER",
                    String.valueOf(target.getId()),
                    Map.of("username", target.getUsername())
            );
        }

        if (roleChanging) {
            auditService.record(
                    AuditActions.ADMIN_ROLE_CHANGED,
                    "ADMIN_USER",
                    String.valueOf(target.getId()),
                    Map.of(
                            "username", target.getUsername(),
                            "from", currentRole.getCode(),
                            "to", newRole.getCode()
                    )
            );
        }

        if (!details.isEmpty()) {
            auditService.record(
                    AuditActions.ADMIN_UPDATED,
                    "ADMIN_USER",
                    String.valueOf(target.getId()),
                    details
            );
        }

        return authService.toResponse(target);
    }

    @Transactional
    @Override
    public AdminResponse deactivate(Long id) {
        return update(id, new UpdateAdminRequest(null, null, null, false, null));
    }

    @Transactional
    @Override
    public AdminResponse activate(Long id) {
        return update(id, new UpdateAdminRequest(null, null, null, true, null));
    }

    @Transactional
    @Override
    public OneTimePasswordResponse resetPassword(Long id, boolean mustChangePassword) {
        AdminPrincipal actor = CurrentAdmin.require();
        AdminUser target = requireAdmin(id);

        if (target.isSuperAdmin()) {
            throw new ForbiddenException(
                    "La contraseña del superadministrador se recupera desde el archivo .confg"
            );
        }
        if (Objects.equals(actor.id(), target.getId())) {
            throw new ForbiddenException("Usa el cambio de contraseña para tu propia cuenta");
        }
        if (target.getRole().getLevel() >= actor.roleLevel()) {
            throw new ForbiddenException("No puedes gestionar una cuenta de tu mismo nivel o superior");
        }

        String generatedPassword = passwordService.generate(20);
        OffsetDateTime now = OffsetDateTime.now();
        target.setPasswordHash(passwordService.hash(generatedPassword));
        target.setMustChangePassword(mustChangePassword);
        target.setPasswordChangedAt(now);
        target.setFailedLoginAttempts(0);
        target.setLockedUntil(null);
        adminUserRepository.save(target);
        resetTokenRepository.invalidateAllForAdmin(target.getId(), now);

        sessionInvalidationService.invalidateAllFor(target.getUsername(), null);
        auditService.record(
                AuditActions.ADMIN_PASSWORD_RESET,
                "ADMIN_USER",
                String.valueOf(target.getId()),
                Map.of(
                        "username", target.getUsername(),
                        "mustChangePassword", mustChangePassword
                )
        );

        return new OneTimePasswordResponse(authService.toResponse(target), generatedPassword);
    }

    private void closePrimaryRegistration() {
        settingsService.set(AdminSettingsService.PRIMARY_COMPLETED, "true");
        settingsService.delete(AdminSettingsService.PRIMARY_TOKEN_HASH);
        configFileService.updatePrimaryRegistration(true, null);
    }

    private void validateAssignableRole(AdminPrincipal actor, AdminRole targetRole, AdminUser target) {
        if (SUPER_ADMIN.equals(targetRole.getCode())) {
            throw new ForbiddenException("No se puede crear otro superadministrador");
        }
        if (targetRole.getLevel() >= actor.roleLevel()) {
            throw new ForbiddenException("No puedes asignar un rol de tu mismo nivel o superior");
        }
        if (ADMIN_PRIMARY.equals(targetRole.getCode())) {
            if (!"SUPER_ADMIN".equals(actor.roleCode())) {
                throw new ForbiddenException("Solo el superadministrador puede crear un administrador principal");
            }
            boolean anotherActivePrimary = target == null
                    ? adminUserRepository.existsByRole_CodeAndActiveTrue(ADMIN_PRIMARY)
                    : !target.isPrimary()
                    && adminUserRepository.existsByRole_CodeAndActiveTrue(ADMIN_PRIMARY);
            if (anotherActivePrimary) {
                throw new ConflictException("Ya existe un administrador principal activo");
            }
        }
        if (target != null && target.isSuperAdmin()) {
            throw new ForbiddenException("El superadministrador no puede cambiarse el rol");
        }
    }

    private void syncSuperAdminConfig(AdminUser superAdmin) {
        configFileService.read()
                .map(BootstrapConfig::superAdmin)
                .filter(superAdminFile -> superAdminFile.password() != null)
                .ifPresent(superAdminFile -> configFileService.updateSuperAdmin(
                        superAdmin.getUsername(),
                        superAdmin.getEmail(),
                        superAdminFile.password()
                ));
    }

    private AdminUser requireAdmin(Long id) {
        return adminUserRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró el administrador " + id));
    }
}

