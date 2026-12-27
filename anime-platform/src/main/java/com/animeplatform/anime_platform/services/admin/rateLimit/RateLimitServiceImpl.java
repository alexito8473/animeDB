package com.animeplatform.anime_platform.services.admin.rateLimit;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

/**
 * Contador atómico en Redis con caída controlada a memoria si Redis no está
 * disponible. El límite por cuenta del reset se guarda además en PostgreSQL,
 * así que la parte crítica no depende de Redis.
 */
@Slf4j
@Service
public class RateLimitServiceImpl implements RateLimitService {

    private final StringRedisTemplate redisTemplate;
    private final boolean redisEnabled;
    private final Map<String, LocalCounter> localCounters = new ConcurrentHashMap<>();

    /**
     * Incrementa el contador y garantiza su caducidad en una sola operación
     * atómica. También repara claves antiguas que se quedaron sin TTL por el
     * patrón no atómico anterior (INCR + EXPIRE por separado).
     */
    private static final DefaultRedisScript<Long> INCREMENT_WITH_TTL_SCRIPT =
            new DefaultRedisScript<>("""
                    local current = redis.call('INCR', KEYS[1])
                    if redis.call('PTTL', KEYS[1]) < 0 then
                      redis.call('PEXPIRE', KEYS[1], ARGV[1])
                    end
                    return current
                    """, Long.class);

    public RateLimitServiceImpl(
            StringRedisTemplate redisTemplate,
            @Value("${app.redis.enabled:true}") boolean redisEnabled
    ) {
        this.redisTemplate = redisTemplate;
        this.redisEnabled = redisEnabled;
    }

    @Override
    public boolean tryAcquire(String key, int limit, Duration window) {
        if (redisEnabled) {
            try {
                Long value = redisTemplate.execute(
                        INCREMENT_WITH_TTL_SCRIPT,
                        List.of(key),
                        String.valueOf(Math.max(1L, window.toMillis()))
                );
                return value == null || value <= limit;
            } catch (Exception ex) {
                log.warn("Redis no disponible para rate limiting; se usa memoria: {}", ex.getMessage());
            }
        }
        return tryAcquireLocal(key, limit, window);
    }

    @Override
    public long current(String key) {
        if (redisEnabled) {
            try {
                String value = redisTemplate.opsForValue().get(key);
                return value == null ? 0 : Long.parseLong(value);
            } catch (Exception ex) {
                log.debug("No se pudo leer el contador de Redis: {}", ex.getMessage());
            }
        }
        LocalCounter counter = localCounters.get(key);
        if (counter == null || counter.expiresAt < System.currentTimeMillis()) {
            return 0;
        }
        return counter.value;
    }

    private synchronized boolean tryAcquireLocal(String key, int limit, Duration window) {
        long now = System.currentTimeMillis();
        LocalCounter counter = localCounters.get(key);
        if (counter == null || counter.expiresAt <= now) {
            counter = new LocalCounter(0, now + window.toMillis());
            localCounters.put(key, counter);
        }
        counter.value++;
        if (localCounters.size() > 10_000) {
            localCounters.entrySet().removeIf(entry -> entry.getValue().expiresAt <= now);
        }
        return counter.value <= limit;
    }

    private static final class LocalCounter {
        private long value;
        private final long expiresAt;

        private LocalCounter(long value, long expiresAt) {
            this.value = value;
            this.expiresAt = expiresAt;
        }
    }
}
