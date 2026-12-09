package com.animeplatform.anime_platform.services.admin.rateLimit;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

import java.time.Duration;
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
                Long value = redisTemplate.opsForValue().increment(key);
                if (value != null && value == 1L) {
                    redisTemplate.expire(key, window);
                }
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
