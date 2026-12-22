package com.animeplatform.anime_platform.services.admin.account;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.ResourceNotFoundException;
import com.animeplatform.anime_platform.dtos.MediaSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.AccountSummaryResponse;
import com.animeplatform.anime_platform.dtos.account.RatedMediaResponse;
import com.animeplatform.anime_platform.dtos.account.WatchProgressResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountForcePasswordChangeRequest;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountPasswordResetRequest;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountPasswordResetResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountSummaryResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminAccountUpdateRequest;
import com.animeplatform.anime_platform.dtos.admin.AdminProfileResponse;
import com.animeplatform.anime_platform.dtos.admin.AdminProfileUpdateRequest;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.Profile;
import com.animeplatform.anime_platform.models.enums.AccountStatus;
import com.animeplatform.anime_platform.repositories.AccountRepository;
import com.animeplatform.anime_platform.repositories.ProfileRepository;
import com.animeplatform.anime_platform.services.account.dashboard.AccountDashboardService;
import com.animeplatform.anime_platform.services.account.session.AccountSessionService;
import com.animeplatform.anime_platform.services.admin.audit.AuditService;
import com.animeplatform.anime_platform.services.admin.password.passwordService.PasswordService;
import com.animeplatform.anime_platform.utils.constants.AuditActions;
import jakarta.persistence.criteria.Predicate;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

@Service
@RequiredArgsConstructor
public class AdminAccountServiceImpl implements AdminAccountService {

    private static final String TARGET_TYPE = "ACCOUNT";
    private static final String MODE_GENERATED = "GENERATED";
    private static final String MODE_MANUAL = "MANUAL";
    private static final Set<Integer> ALLOWED_MAX_AGES = Set.of(0, 7, 13, 16, 18);

    private final AccountRepository accountRepository;
    private final ProfileRepository profileRepository;
    private final PasswordService passwordService;
    private final AccountSessionService accountSessionService;
    private final AuditService auditService;
    private final AccountDashboardService dashboardService;

    @Override
    @Transactional(readOnly = true)
    public Page<AdminAccountSummaryResponse> list(
            String search,
            AccountStatus status,
            Pageable pageable
    ) {
        Specification<Account> specification = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            if (search != null && !search.isBlank()) {
                String like = "%" + search.trim().toLowerCase(Locale.ROOT) + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(root.get("email")), like),
                        cb.like(cb.lower(cb.coalesce(root.get("accountName"), "")), like)
                ));
            }
            if (status != null) {
                predicates.add(cb.equal(root.get("status"), status));
            }
            return cb.and(predicates.toArray(Predicate[]::new));
        };

        return accountRepository.findAll(specification, pageable).map(this::toSummary);
    }

    @Override
    @Transactional(readOnly = true)
    public AdminAccountResponse get(Long id) {
        return toResponse(requireAccount(id));
    }

    @Override
    @Transactional
    public AdminAccountResponse update(Long id, AdminAccountUpdateRequest request) {
        Account account = requireAccount(id);
        Map<String, Object> details = new LinkedHashMap<>();

        String newEmail = null;
        if (request.email() != null) {
            String email = request.email().trim().toLowerCase(Locale.ROOT);
            if (email.isEmpty()) {
                throw new BadRequestException("El correo es obligatorio");
            }
            if (!email.equalsIgnoreCase(account.getEmail())) {
                if (accountRepository.existsByEmailIgnoreCase(email)) {
                    throw new ConflictException("Ese correo ya está registrado");
                }
                newEmail = email;
            }
        }

        String newAccountName = null;
        boolean accountNameChanged = false;
        if (request.accountName() != null) {
            String name = request.accountName().trim();
            String normalized = name.isEmpty() ? null : name;
            if (!java.util.Objects.equals(normalized, account.getAccountName())) {
                newAccountName = normalized;
                accountNameChanged = true;
            }
        }

        List<ProfilePlan> profilePlans = request.profiles() == null
                ? List.of()
                : planProfileChanges(account, request.profiles());

        if (newEmail != null) {
            details.put("emailFrom", account.getEmail());
            details.put("emailTo", newEmail);
            account.setEmail(newEmail);
        }
        if (accountNameChanged) {
            details.put("accountNameFrom", account.getAccountName());
            details.put("accountNameTo", newAccountName);
            account.setAccountName(newAccountName);
        }
        if (request.emailVerified() != null) {
            boolean currentlyVerified = account.getEmailVerifiedAt() != null;
            if (request.emailVerified() != currentlyVerified) {
                if (request.emailVerified()) {
                    account.setEmailVerifiedAt(OffsetDateTime.now());
                } else {
                    account.setEmailVerifiedAt(null);
                }
                details.put("emailVerified", request.emailVerified());
            }
        }

        if (!profilePlans.isEmpty()) {
            applyProfilePlans(account, profilePlans, details);
        }

        try {
            accountRepository.saveAndFlush(account);
        } catch (DataIntegrityViolationException ex) {
            throw new ConflictException("Los datos entran en conflicto con otra cuenta o perfil");
        }

        if (!details.isEmpty()) {
            auditService.record(
                    AuditActions.ACCOUNT_UPDATED,
                    TARGET_TYPE,
                    String.valueOf(account.getId()),
                    details
            );
        }

        return toResponse(account);
    }

    @Override
    @Transactional
    public AdminAccountResponse suspend(Long id) {
        Account account = requireAccount(id);
        if (account.getStatus() == AccountStatus.DELETED) {
            throw new BadRequestException("Reactiva la cuenta antes de suspenderla");
        }
        if (account.getStatus() != AccountStatus.SUSPENDED) {
            account.setStatus(AccountStatus.SUSPENDED);
            accountSessionService.invalidateAll(account);
            auditService.record(
                    AuditActions.ACCOUNT_SUSPENDED,
                    TARGET_TYPE,
                    String.valueOf(account.getId()),
                    accountAuditDetails(account)
            );
        }
        return toResponse(account);
    }

    @Override
    @Transactional
    public AdminAccountResponse reactivate(Long id) {
        Account account = requireAccount(id);
        if (account.getStatus() != AccountStatus.ACTIVE) {
            account.setStatus(AccountStatus.ACTIVE);
            accountSessionService.invalidateAll(account);
            auditService.record(
                    AuditActions.ACCOUNT_REACTIVATED,
                    TARGET_TYPE,
                    String.valueOf(account.getId()),
                    accountAuditDetails(account)
            );
        }
        return toResponse(account);
    }

    @Override
    @Transactional
    public AdminAccountResponse delete(Long id) {
        Account account = requireAccount(id);
        if (account.getStatus() != AccountStatus.DELETED) {
            account.setStatus(AccountStatus.DELETED);
            accountSessionService.invalidateAll(account);
            auditService.record(
                    AuditActions.ACCOUNT_DELETED,
                    TARGET_TYPE,
                    String.valueOf(account.getId()),
                    accountAuditDetails(account)
            );
        }
        return toResponse(account);
    }

    @Override
    @Transactional
    public AdminAccountPasswordResetResponse resetPassword(
            Long id,
            AdminAccountPasswordResetRequest request
    ) {
        Account account = requireAccount(id);
        if (account.getStatus() == AccountStatus.DELETED) {
            throw new BadRequestException("Reactiva la cuenta antes de restablecer la contraseña");
        }

        String mode = normalizeMode(request.mode());
        String rawPassword;
        if (MODE_MANUAL.equals(mode)) {
            rawPassword = request.password();
            if (rawPassword == null || rawPassword.isBlank()) {
                throw new BadRequestException("Escribe la contraseña nueva");
            }
            passwordService.validate(rawPassword, account.getAccountName(), account.getEmail());
        } else {
            rawPassword = passwordService.generate(20);
        }

        account.setPasswordHash(passwordService.hash(rawPassword));
        account.setPasswordChangedAt(OffsetDateTime.now());
        account.setMustChangePassword(request.mustChangePassword());
        accountSessionService.invalidateAll(account);

        Map<String, Object> details = new LinkedHashMap<>(accountAuditDetails(account));
        details.put("mode", mode);
        details.put("mustChangePassword", request.mustChangePassword());
        auditService.record(
                AuditActions.ACCOUNT_PASSWORD_RESET,
                TARGET_TYPE,
                String.valueOf(account.getId()),
                details
        );

        return new AdminAccountPasswordResetResponse(
                toResponse(account),
                MODE_GENERATED.equals(mode) ? rawPassword : null,
                mode
        );
    }

    @Override
    @Transactional
    public AdminAccountResponse forcePasswordChange(
            Long id,
            AdminAccountForcePasswordChangeRequest request
    ) {
        Account account = requireAccount(id);
        boolean mustChange = Boolean.TRUE.equals(request.mustChangePassword());
        if (mustChange && account.getStatus() == AccountStatus.DELETED) {
            throw new BadRequestException("Reactiva la cuenta antes de exigir el cambio de contraseña");
        }
        if (account.isMustChangePassword() != mustChange) {
            account.setMustChangePassword(mustChange);
            accountRepository.save(account);
            Map<String, Object> details = new LinkedHashMap<>(accountAuditDetails(account));
            details.put("mustChangePassword", mustChange);
            auditService.record(
                    AuditActions.ACCOUNT_FORCE_PASSWORD_CHANGE,
                    TARGET_TYPE,
                    String.valueOf(account.getId()),
                    details
            );
        }
        return toResponse(account);
    }

    @Override
    @Transactional
    public AdminAccountResponse revokeSessions(Long id) {
        Account account = requireAccount(id);
        accountSessionService.invalidateAll(account);
        auditService.record(
                AuditActions.ACCOUNT_SESSIONS_REVOKED,
                TARGET_TYPE,
                String.valueOf(account.getId()),
                accountAuditDetails(account)
        );
        return toResponse(account);
    }

    @Override
    @Transactional(readOnly = true)
    public AccountSummaryResponse summary(Long id) {
        return dashboardService.summary(requireAccount(id));
    }

    @Override
    @Transactional(readOnly = true)
    public List<MediaSummaryResponse> favorites(Long id) {
        return dashboardService.favorites(requireAccount(id));
    }

    @Override
    @Transactional(readOnly = true)
    public List<RatedMediaResponse> ratings(Long id) {
        return dashboardService.ratings(requireAccount(id));
    }

    @Override
    @Transactional(readOnly = true)
    public List<WatchProgressResponse> history(Long id, int limit) {
        return dashboardService.history(requireAccount(id), limit);
    }

    @Override
    @Transactional(readOnly = true)
    public List<WatchProgressResponse> continueWatching(Long id, int limit) {
        return dashboardService.continueWatching(requireAccount(id), limit);
    }

    private List<ProfilePlan> planProfileChanges(
            Account account,
            List<AdminProfileUpdateRequest> requests
    ) {
        if (requests.isEmpty()) {
            throw new BadRequestException("La cuenta debe conservar al menos un perfil");
        }

        List<Profile> existing = new ArrayList<>(
                profileRepository.findByAccountIdOrderByNameAsc(account.getId())
        );
        Map<Long, Profile> existingById = new HashMap<>();
        for (Profile profile : existing) {
            existingById.put(profile.getId(), profile);
        }

        Set<Long> seenIds = new HashSet<>();
        List<ProfilePlan> plans = new ArrayList<>();

        for (AdminProfileUpdateRequest item : requests) {
            Profile profile = null;
            boolean created = false;
            if (item.id() != null) {
                if (!seenIds.add(item.id())) {
                    throw new BadRequestException("Hay un perfil repetido en la petición");
                }
                profile = existingById.get(item.id());
                if (profile == null) {
                    throw new ResourceNotFoundException("El perfil indicado no pertenece a esta cuenta");
                }
            } else {
                created = true;
            }

            String name = item.name() == null ? "" : item.name().trim();
            if (name.isEmpty()) {
                throw new BadRequestException("El nombre del perfil es obligatorio");
            }
            if (name.length() > 80) {
                throw new BadRequestException("El nombre del perfil es demasiado largo");
            }

            if (item.maxAge() != null && !ALLOWED_MAX_AGES.contains(item.maxAge())) {
                throw new BadRequestException("La edad máxima del perfil no es válida");
            }

            String language;
            if (item.language() != null && !item.language().isBlank()) {
                language = item.language().trim();
                if (language.length() > 10) {
                    throw new BadRequestException("El idioma del perfil es demasiado largo");
                }
            } else {
                language = created ? "es" : profile.getLanguage();
            }

            boolean kids = item.kids() != null
                    ? item.kids()
                    : !created && profile.isKids();

            plans.add(new ProfilePlan(profile, created, name, kids, item.maxAge(), language));
        }

        Map<Long, String> desiredNames = new HashMap<>();
        for (ProfilePlan plan : plans) {
            if (!plan.created()) {
                desiredNames.put(plan.profile().getId(), plan.name());
            }
        }

        Set<String> finalNames = new HashSet<>();
        for (Profile profile : existing) {
            String finalName = desiredNames.getOrDefault(profile.getId(), profile.getName());
            String key = finalName == null ? "" : finalName.trim().toLowerCase(Locale.ROOT);
            if (!finalNames.add(key)) {
                throw new ConflictException("Ya existe un perfil con ese nombre en la cuenta");
            }
        }
        for (ProfilePlan plan : plans) {
            if (plan.created()) {
                String key = plan.name().trim().toLowerCase(Locale.ROOT);
                if (!finalNames.add(key)) {
                    throw new ConflictException("Ya existe un perfil con ese nombre en la cuenta");
                }
            }
        }

        return plans;
    }

    private void applyProfilePlans(
            Account account,
            List<ProfilePlan> plans,
            Map<String, Object> details
    ) {
        int created = 0;
        List<String> names = new ArrayList<>();
        for (ProfilePlan plan : plans) {
            Profile profile = plan.profile();
            if (plan.created()) {
                profile = new Profile();
                profile.setAccount(account);
                created++;
            }
            profile.setName(plan.name());
            profile.setKids(plan.kids());
            profile.setMaxAge(plan.maxAge());
            profile.setLanguage(plan.language());
            profileRepository.save(profile);
            names.add(plan.name());
        }
        details.put("profilesUpdated", plans.size());
        details.put("profilesCreated", created);
        details.put("profileNames", names);
    }

    private String normalizeMode(String mode) {
        if (mode == null || mode.isBlank()) {
            return MODE_GENERATED;
        }
        String normalized = mode.trim().toUpperCase(Locale.ROOT);
        if (!MODE_GENERATED.equals(normalized) && !MODE_MANUAL.equals(normalized)) {
            throw new BadRequestException("El modo debe ser GENERATED o MANUAL");
        }
        return normalized;
    }

    private Map<String, Object> accountAuditDetails(Account account) {
        Map<String, Object> details = new LinkedHashMap<>();
        details.put("email", account.getEmail());
        if (account.getAccountName() != null) {
            details.put("accountName", account.getAccountName());
        }
        details.put("status", account.getStatus().name());
        return details;
    }

    private Account requireAccount(Long id) {
        return accountRepository.findById(id)
                .orElseThrow(() -> new ResourceNotFoundException("No se encontró la cuenta " + id));
    }

    private AdminAccountSummaryResponse toSummary(Account account) {
        return new AdminAccountSummaryResponse(
                account.getId(),
                account.getEmail(),
                account.getAccountName(),
                account.getStatus(),
                account.getEmailVerifiedAt() != null,
                account.isMustChangePassword(),
                account.getLastLoginAt(),
                account.getCreatedAt()
        );
    }

    private AdminAccountResponse toResponse(Account account) {
        List<AdminProfileResponse> profiles = profileRepository
                .findByAccountIdOrderByNameAsc(account.getId())
                .stream()
                .map(profile -> new AdminProfileResponse(
                        profile.getId(),
                        profile.getName(),
                        profile.isKids(),
                        profile.getMaxAge(),
                        profile.getLanguage(),
                        profile.getCreatedAt(),
                        profile.getUpdatedAt()
                ))
                .toList();

        return new AdminAccountResponse(
                account.getId(),
                account.getEmail(),
                account.getAccountName(),
                account.getStatus(),
                account.getEmailVerifiedAt() != null,
                account.getEmailVerifiedAt(),
                account.isMustChangePassword(),
                account.getPasswordChangedAt(),
                account.getLastLoginAt(),
                account.getCreatedAt(),
                account.getUpdatedAt(),
                profiles
        );
    }

    private record ProfilePlan(
            Profile profile,
            boolean created,
            String name,
            boolean kids,
            Integer maxAge,
            String language
    ) {
    }
}
