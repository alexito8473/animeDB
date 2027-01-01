package com.animeplatform.anime_platform.services.account.auth;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.TooManyRequestsException;
import com.animeplatform.anime_platform.config.exceptions.UnauthorizedException;
import com.animeplatform.anime_platform.dtos.account.AccountChangePasswordRequest;
import com.animeplatform.anime_platform.dtos.account.AccountLoginRequest;
import com.animeplatform.anime_platform.dtos.account.AccountRegisterRequest;
import com.animeplatform.anime_platform.dtos.account.AccountSessionResponse;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.enums.AccountStatus;
import com.animeplatform.anime_platform.repositories.AccountRepository;
import com.animeplatform.anime_platform.security.ClientRequestInfo;
import com.animeplatform.anime_platform.services.account.profile.AccountProfileService;
import com.animeplatform.anime_platform.services.account.session.AccountSessionService;
import com.animeplatform.anime_platform.services.admin.password.passwordService.PasswordService;
import com.animeplatform.anime_platform.services.admin.rateLimit.RateLimitService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.Locale;

@Service
@RequiredArgsConstructor
public class AccountAuthServiceImpl implements AccountAuthService {

    private static final int LOGIN_IP_LIMIT = 30;
    private static final int LOGIN_EMAIL_LIMIT = 10;
    private static final int REGISTER_IP_LIMIT = 8;

    private final AccountRepository accountRepository;
    private final PasswordService passwordService;
    private final RateLimitService rateLimitService;
    private final AccountProfileService profileService;
    private final AccountSessionService sessionService;

    @Override
    @Transactional
    public AccountSessionResponse register(
            AccountRegisterRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        String ip = ClientRequestInfo.ip(request);
        if (!rateLimitService.tryAcquire(
                "account-register:ip:" + ip,
                REGISTER_IP_LIMIT,
                Duration.ofHours(1)
        )) {
            throw new TooManyRequestsException(
                    "Demasiados registros desde esta conexión. Espera unos minutos."
            );
        }

        String email = normalizeEmail(requestBody.email());
        if (accountRepository.existsByEmailIgnoreCase(email)) {
            throw new ConflictException("Ese correo ya está registrado");
        }

        String name = normalizeName(requestBody.name(), email);
        passwordService.validate(requestBody.password(), name, email);

        Account account = new Account();
        account.setEmail(email);
        account.setPasswordHash(passwordService.hash(requestBody.password()));
        account.setAccountName(name);
        account.setStatus(AccountStatus.ACTIVE);
        account.setLastLoginAt(OffsetDateTime.now());

        try {
            account = accountRepository.saveAndFlush(account);
        } catch (DataIntegrityViolationException ex) {
            throw new ConflictException("Ese correo ya está registrado");
        }

        profileService.getOrCreateDefault(account);
        sessionService.createSession(
                account,
                Boolean.TRUE.equals(requestBody.rememberMe()),
                request,
                response
        );

        return toResponse(account);
    }

    @Override
    @Transactional
    public AccountSessionResponse login(
            AccountLoginRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        String email = normalizeEmail(requestBody.email());
        String ip = ClientRequestInfo.ip(request);

        if (!rateLimitService.tryAcquire(
                "account-login:ip:" + ip,
                LOGIN_IP_LIMIT,
                Duration.ofMinutes(15)
        ) || !rateLimitService.tryAcquire(
                "account-login:email:" + email,
                LOGIN_EMAIL_LIMIT,
                Duration.ofMinutes(15)
        )) {
            throw new TooManyRequestsException(
                    "Demasiados intentos. Espera unos minutos antes de volver a probar."
            );
        }

        Account account = accountRepository.findByEmailIgnoreCase(email)
                .filter(candidate -> candidate.getStatus() == AccountStatus.ACTIVE)
                .orElseThrow(() -> new UnauthorizedException("Correo o contraseña incorrectos"));

        if (!passwordService.matches(requestBody.password(), account.getPasswordHash())) {
            throw new UnauthorizedException("Correo o contraseña incorrectos");
        }

        account.setLastLoginAt(OffsetDateTime.now());
        account = accountRepository.save(account);
        profileService.getOrCreateDefault(account);

        sessionService.createSession(
                account,
                Boolean.TRUE.equals(requestBody.rememberMe()),
                request,
                response
        );

        return toResponse(account);
    }

    @Override
    @Transactional
    public AccountSessionResponse completeQrLogin(
            Long accountId,
            boolean rememberMe,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        Account account = accountRepository.findById(accountId)
                .filter(candidate -> candidate.getStatus() == AccountStatus.ACTIVE)
                .orElseThrow(() -> new UnauthorizedException(
                        "La cuenta ya no está activa. Vuelve a iniciar sesión."
                ));

        account.setLastLoginAt(OffsetDateTime.now());
        account = accountRepository.save(account);
        profileService.getOrCreateDefault(account);
        sessionService.createSession(account, rememberMe, request, response);
        return toResponse(account);
    }

    @Override
    public AccountSessionResponse me(HttpServletRequest request) {
        return toResponse(sessionService.requireAccountAllowingPasswordChange(request));
    }

    @Override
    @Transactional
    public AccountSessionResponse changePassword(
            AccountChangePasswordRequest requestBody,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        Account account = sessionService.requireAccountAllowingPasswordChange(request);

        if (!passwordService.matches(requestBody.currentPassword(), account.getPasswordHash())) {
            throw new BadRequestException("La contraseña actual no es correcta");
        }
        if (passwordService.matches(requestBody.newPassword(), account.getPasswordHash())) {
            throw new BadRequestException("La nueva contraseña debe ser distinta de la actual");
        }
        passwordService.validate(
                requestBody.newPassword(),
                account.getAccountName(),
                account.getEmail()
        );

        account.setPasswordHash(passwordService.hash(requestBody.newPassword()));
        account.setPasswordChangedAt(OffsetDateTime.now());
        account.setMustChangePassword(false);
        sessionService.invalidateAll(account);
        sessionService.refreshSession(account, request, response);

        return toResponse(account);
    }

    @Override
    public void logout(HttpServletRequest request, HttpServletResponse response) {
        sessionService.clearSession(request, response);
    }

    private String normalizeEmail(String value) {
        return value == null ? "" : value.trim().toLowerCase(Locale.ROOT);
    }

    private String normalizeName(String value, String email) {
        String name = value == null ? "" : value.trim();
        if (name.isBlank()) {
            name = email.contains("@") ? email.substring(0, email.indexOf('@')) : "Usuario";
        }
        return name.length() <= 120 ? name : name.substring(0, 120);
    }

    private AccountSessionResponse toResponse(Account account) {
        return new AccountSessionResponse(
                account.getId(),
                account.getEmail(),
                account.getAccountName(),
                account.isMustChangePassword(),
                account.getCreatedAt(),
                account.getLastLoginAt()
        );
    }
}
