package com.animeplatform.anime_platform.services.account.session;

import com.animeplatform.anime_platform.config.exceptions.ForbiddenException;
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

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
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
 * cookie contiene un token opaco y el identificador de cuenta, la versión de
 * sesión y si era persistente viven en Redis (o en memoria si Redis no está
 * disponible). Así una sesión pública nunca puede satisfacer /api/admin/**.
 */
@Slf4j
@Service
public class AccountSessionServiceImpl implements AccountSessionService {

    private static final String KEY_PREFIX = "animedb:account:session:";
    private static final String VALUE_SEPARATOR = ":";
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
        SessionData sessionData = new SessionData(
                account.getId(),
                account.getSessionVersion(),
                rememberMe
        );

        String storageKey = storageKey(token);

        // La copia en memoria solo se usa como respaldo si Redis no está
        // disponible. Con Redis activo la sesión vive únicamente en Redis para
        // que todas las instancias compartan el mismo estado.
        boolean storedInRedis = false;
        if (redisEnabled) {
            try {
                redisTemplate.opsForValue().set(storageKey, encode(sessionData), ttl);
                storedInRedis = true;
            } catch (Exception ex) {
                log.warn("Redis no disponible para la sesión pública; se usa memoria: {}", ex.getMessage());
            }
        }

        if (!storedInRedis) {
            localSessions.put(
                    storageKey,
                    new LocalSession(
                            sessionData.accountId(),
                            sessionData.sessionVersion(),
                            sessionData.rememberMe(),
                            System.currentTimeMillis() + ttl.toMillis()
                    )
            );
            cleanupLocalSessions();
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

        SessionData sessionData = sessionData(token);
        if (sessionData == null) {
            return Optional.empty();
        }

        Optional<Account> account = accountRepository.findById(sessionData.accountId())
                .filter(candidate -> candidate.getStatus() == AccountStatus.ACTIVE)
                .filter(candidate -> candidate.getSessionVersion() == sessionData.sessionVersion());

        if (account.isEmpty()) {
            removeToken(token);
            return Optional.empty();
        }

        return account;
    }

    @Override
    public Account requireAccount(HttpServletRequest request) {
        Account account = resolve(request)
                .orElseThrow(() -> new UnauthorizedException("Inicia sesión para continuar"));
        if (account.isMustChangePassword()) {
            throw new ForbiddenException("Debes cambiar tu contraseña antes de continuar");
        }
        return account;
    }

    @Override
    public Account requireAccountAllowingPasswordChange(HttpServletRequest request) {
        return resolve(request)
                .orElseThrow(() -> new UnauthorizedException("Inicia sesión para continuar"));
    }

    @Override
    public void invalidateAll(Account account) {
        account.setSessionVersion(account.getSessionVersion() + 1);
        accountRepository.save(account);
    }

    @Override
    public void refreshSession(
            Account account,
            HttpServletRequest request,
            HttpServletResponse response
    ) {
        String token = readToken(request);
        SessionData current = token == null ? null : sessionData(token);
        boolean rememberMe = current != null && current.rememberMe();
        createSession(account, rememberMe, request, response);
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

    private SessionData sessionData(String token) {
        String key = storageKey(token);

        LocalSession local = localSessions.get(key);
        if (local != null) {
            if (local.expiresAt < System.currentTimeMillis()) {
                localSessions.remove(key);
            } else {
                return new SessionData(local.accountId(), local.sessionVersion(), local.rememberMe());
            }
        }

        if (!redisEnabled) {
            return null;
        }

        try {
            String value = redisTemplate.opsForValue().get(key);
            return value == null ? null : decode(value);
        } catch (Exception ex) {
            log.debug("No se pudo leer la sesión pública de Redis: {}", ex.getMessage());
            return null;
        }
    }

    /**
     * El token opaco nunca se guarda tal cual en Redis ni en memoria: la clave
     * es su hash SHA-256. Así una lectura del almacén no permite reutilizar la
     * cookie de sesión.
     */
    private String storageKey(String token) {
        return KEY_PREFIX + sha256(token);
    }

    private String sha256(String token) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(digest.digest(token.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 no disponible", ex);
        }
    }

    private String encode(SessionData data) {
        return data.accountId()
                + VALUE_SEPARATOR + data.sessionVersion()
                + VALUE_SEPARATOR + (data.rememberMe() ? "1" : "0");
    }

    private SessionData decode(String value) {
        String[] parts = value.split(VALUE_SEPARATOR);
        if (parts.length == 0) {
            return null;
        }
        try {
            Long accountId = Long.parseLong(parts[0]);
            int version = parts.length >= 2 ? Integer.parseInt(parts[1]) : 0;
            boolean rememberMe = parts.length >= 3 && "1".equals(parts[2]);
            return new SessionData(accountId, version, rememberMe);
        } catch (NumberFormatException ex) {
            return null;
        }
    }

    private void removeToken(String token) {
        String key = storageKey(token);
        localSessions.remove(key);
        if (redisEnabled) {
            try {
                redisTemplate.delete(key);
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
        // Si aun así se supera el límite, se descartan las entradas más
        // antiguas para que la memoria de respaldo nunca crezca sin control.
        if (localSessions.size() > LOCAL_MAX_ENTRIES) {
            int toRemove = localSessions.size() - LOCAL_MAX_ENTRIES;
            var iterator = localSessions.entrySet().iterator();
            while (iterator.hasNext() && toRemove > 0) {
                iterator.next();
                iterator.remove();
                toRemove--;
            }
        }
    }

    private record LocalSession(Long accountId, int sessionVersion, boolean rememberMe, long expiresAt) {
    }

    private record SessionData(Long accountId, int sessionVersion, boolean rememberMe) {
    }
}
