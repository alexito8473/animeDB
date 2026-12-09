package com.animeplatform.anime_platform.services.admin.catalog;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

import java.util.concurrent.atomic.AtomicLong;
/**
 * Versión global del catálogo. Las claves de caché incluyen esta versión, de
 * modo que una escritura invalida de forma lógica todo lo anterior sin tener
 * que borrar claves una a una. Las claves antiguas caducan por TTL.
 */
@Slf4j
@Service("catalogVersionService")
public class CatalogVersionServiceImpl implements CatalogVersionService {

    private final StringRedisTemplate redisTemplate;
    private final boolean redisEnabled;
    private final AtomicLong localVersion = new AtomicLong(1);

    public CatalogVersionServiceImpl(
            StringRedisTemplate redisTemplate,
            @Value("${app.redis.enabled:true}") boolean redisEnabled
    ) {
        this.redisTemplate = redisTemplate;

        this.redisEnabled = redisEnabled;
    }

    public long current() {
        if (redisEnabled) {
            try {
                String value = redisTemplate.opsForValue().get(KEY);
                if (value != null) {
                    return Long.parseLong(value);
                }
                redisTemplate.opsForValue().setIfAbsent(KEY, "1");
                return 1L;
            } catch (Exception ex) {
                log.debug("No se pudo leer la versión del catálogo en Redis: {}", ex.getMessage());
            }
        }
        return localVersion.get();
    }

    public long bump() {
        long local = localVersion.incrementAndGet();
        if (redisEnabled) {
            try {
                Long value = redisTemplate.opsForValue().increment(KEY);
                if (value != null) {
                    return value;
                }
            } catch (Exception ex) {
                log.warn("No se pudo incrementar la versión del catálogo en Redis: {}", ex.getMessage());
            }
        }
        return local;
    }
}
