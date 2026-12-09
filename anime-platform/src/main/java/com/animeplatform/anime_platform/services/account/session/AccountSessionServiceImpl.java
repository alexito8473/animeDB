package com.animeplatform.anime_platform.services.account.session;

import com.animeplatform.anime_platform.config.exceptions.UnauthorizedException;
import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.models.enums.AccountStatus;
import com.animeplatform.anime_platform.repositories.AccountRepository;
import jakarta.servlet.http.Cookie;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.http.HttpHeaders;
import org.springframework.http.ResponseCookie;
import org.springframework.stereotype.Service;

import java.security.SecureRandom;
import java.time.Duration;
import java.util.HexFormat;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Sesión propia de los usuarios públicos.
 *
 * No reutiliza la sesión de Spring Security ni la de los administradores: la
 * cookie contiene un token opaco y el identificador de cuenta vive en Redis.
 * Así una sesión pública nunca puede satisfacer /api/admin/**.
 */
@Slf4j
@Service
public class AccountSessionServiceImpl implements AccountSessionService {

    private static final String KEY_PREFIX = "animedb:account:session:";
    private static final Duration LOCAL_MAX_AGE = Duration.ofDays(30);
    private static final int LOCAL_MAX_ENTRIES = 10_000;

    private final AccountRepository accountRepository;
    private final StringRedisTemplate redisTemplate;
    private final boolean redisEnabled;
    private final Duration sessionTimeout;
    private final Duration rememberMeTimeout;
    private final String cookieName;
    private final boolean secureCookie;
    private final SecureRandom secureRandom = new SecureRandom();
    private final Map<String, LocalSession> localSessions = new ConcurrentHashMap<>();

    public AccountSessionServiceImpl(
            AccountRepository accountRepository,
            StringRedisTemplate redisTemplate,
            @Value("${app.redis.enabled:true}") boolean redisEnabled,
            @Value("${app.account.session.timeout:8h}") Duration sessionTimeout,
            @Value("${app.account.session.remember-me-timeout:30d}") Duration rememberMeTimeout,
            @Value("${app.account.session.cookie-name:ANIMEDB_ACCOUNT_SESSION}") String cookieName,
            @Value("${server.servlet.session.cookie.secure:false}") boolean secureCookie
    ) {
        this.accountRepository = accountRepository;
        this.redisTemplate = redisTemplate;
        this.redisEnabled = redisEnabled;
        this.sessionTimeout = sessionTimeout;
        this.rememberMeTimeout = rememberMeTimeout;
        this.cookieName = cookieName;
        this.secureCookie = secureCookie;
    }

    @Override
    public void createSession(
            Account account,
            boolean rememberMe,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        String previousToken = readToken(request);
        if (previousToken != null) {
            removeToken(previousToken);
        }

        String token = newToken();
        Duration ttl = rememberMe ? rememberMeTimeout : sessionTimeout;

        localSessions.put(token, new LocalSession(account.getId(), System.currentTimeMillis() + ttl.toMillis()));
        cleanupLocalSessions();

        if (redisEnabled) {
            try {
                redisTemplate.opsForValue().set(KEY_PREFIX + token, String.valueOf(account.getId()), ttl);
            } catch (Exception ex) {
                log.warn("Redis no disponible para la sesión pública; se usa memoria: {}", ex.getMessage());
            }
        }

        ResponseCookie.ResponseCookieBuilder builder = ResponseCookie.from(cookieName, token)
                .httpOnly(true)
                .secure(secureCookie)
                .sameSite("Lax")
                .path("/");

        if (rememberMe) {
            builder.maxAge(ttl);
        }

        response.addHeader(HttpHeaders.SET_COOKIE, builder.build().toString());
    }

    @Override
    public Optional<Account> resolve(HttpServletRequest request) {
        String token = readToken(request);
        if (token == null) {
            return Optional.empty();
        }

        Long accountId = localAccountId(token);
        if (accountId == null && redisEnabled) {
            try {
                String value = redisTemplate.opsForValue().get(KEY_PREFIX + token);
                if (value != null) {
                    accountId = Long.parseLong(value);
                }
            } catch (Exception ex) {
                log.debug("No se pudo leer la sesión pública de Redis: {}", ex.getMessage());
            }
        }

        if (accountId == null) {
            return Optional.empty();
        }

        Optional<Account> account = accountRepository.findById(accountId)
                .filter(candidate -> candidate.getStatus() == AccountStatus.ACTIVE);

        if (account.isEmpty()) {
            removeToken(token);
            return Optional.empty();
        }

        return account;
    }

    @Override
    public Account requireAccount(HttpServletRequest request) {
        return resolve(request)
                .orElseThrow(() -> new UnauthorizedException("Inicia sesión para continuar"));
    }

    @Override
    public void clearSession(HttpServletRequest request, HttpServletResponse response) {
        String token = readToken(request);
        if (token != null) {
            removeToken(token);
        }

        ResponseCookie expired = ResponseCookie.from(cookieName, "")
                .httpOnly(true)
                .secure(secureCookie)
                .sameSite("Lax")
                .path("/")
                .maxAge(0)
                .build();
        response.addHeader(HttpHeaders.SET_COOKIE, expired.toString());
    }

    private String newToken() {
        byte[] bytes = new byte[32];
        secureRandom.nextBytes(bytes);
        return HexFormat.of().formatHex(bytes);
    }

    private String readToken(HttpServletRequest request) {
        Cookie[] cookies = request.getCookies();
        if (cookies == null) {
            return null;
        }
        for (Cookie cookie : cookies) {
            if (cookieName.equals(cookie.getName())) {
                String value = cookie.getValue();
                return value == null || value.isBlank() ? null : value;
            }
        }
        return null;
    }

    private Long localAccountId(String token) {
        LocalSession session = localSessions.get(token);
        if (session == null) {
            return null;
        }
        if (session.expiresAt < System.currentTimeMillis()) {
            localSessions.remove(token);
            return null;
        }
        return session.accountId;
    }

    private void removeToken(String token) {
        localSessions.remove(token);
        if (redisEnabled) {
            try {
                redisTemplate.delete(KEY_PREFIX + token);
            } catch (Exception ex) {
                log.debug("No se pudo borrar la sesión pública de Redis: {}", ex.getMessage());
            }
        }
    }

    private void cleanupLocalSessions() {
        if (localSessions.size() <= LOCAL_MAX_ENTRIES) {
            return;
        }
        long now = System.currentTimeMillis();
        localSessions.entrySet().removeIf(entry -> entry.getValue().expiresAt <= now);
    }

    private record LocalSession(Long accountId, long expiresAt) {
    }
}
