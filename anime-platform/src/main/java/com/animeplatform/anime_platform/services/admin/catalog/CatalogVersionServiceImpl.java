package com.animeplatform.anime_platform.services.admin.catalog;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

import java.time.Duration;
import java.util.concurrent.atomic.AtomicLong;

/**
 * Versión global del catálogo. Las claves de caché incluyen esta versión, de
 * modo que una escritura invalida de forma lógica todo lo anterior sin tener
 * que borrar claves una a una. Las claves antiguas caducan por TTL.
 *
 * <p>La versión se cachea localmente durante un intervalo muy corto para no
 * consultar Redis en cada lectura de caché. Un {@link #bump()} local actualiza
 * la caché al instante; los cambios de otras instancias se ven como máximo tras
 * ese intervalo (500 ms por defecto).</p>
 */
@Slf4j
@Service("catalogVersionService")
public class CatalogVersionServiceImpl implements CatalogVersionService {

    private final StringRedisTemplate redisTemplate;
    private final boolean redisEnabled;
    private final long localCacheTtlNanos;
    private final AtomicLong localVersion = new AtomicLong(1);

    private volatile long cachedVersion = 1L;
    private volatile long cachedUntilNanos = 0L;

    public CatalogVersionServiceImpl(
            StringRedisTemplate redisTemplate,
            @Value("${app.redis.enabled:true}") boolean redisEnabled,
            @Value("${app.catalog.version-cache-ttl:500ms}") Duration localCacheTtl
    ) {
        this.redisTemplate = redisTemplate;
        this.redisEnabled = redisEnabled;
        this.localCacheTtlNanos = Math.max(0L, localCacheTtl.toNanos());
    }

    public long current() {
        if (localCacheTtlNanos > 0) {
            long now = System.nanoTime();
            if (now < cachedUntilNanos) {
                return cachedVersion;
            }
        }

        if (redisEnabled) {
            try {
                String value = redisTemplate.opsForValue().get(KEY);
                long version;
                if (value != null) {
                    version = Long.parseLong(value);
                } else {
                    redisTemplate.opsForValue().setIfAbsent(KEY, "1");
                    version = 1L;
                }
                cacheLocally(version);
                return version;
            } catch (Exception ex) {
                log.debug("No se pudo leer la versión del catálogo en Redis: {}", ex.getMessage());
            }
        }
        return localVersion.get();
    }

    public long bump() {
        long local = localVersion.incrementAndGet();
        long result = local;
        if (redisEnabled) {
            try {
                Long value = redisTemplate.opsForValue().increment(KEY);
                if (value != null) {
                    result = value;
                    localVersion.updateAndGet(current -> Math.max(current, value));
                }
            } catch (Exception ex) {
                log.warn("No se pudo incrementar la versión del catálogo en Redis: {}", ex.getMessage());
            }
        }
        cacheLocally(result);
        return result;
    }

    private void cacheLocally(long version) {
        this.cachedVersion = version;
        this.cachedUntilNanos = localCacheTtlNanos > 0
                ? System.nanoTime() + localCacheTtlNanos
                : 0L;
    }
}
