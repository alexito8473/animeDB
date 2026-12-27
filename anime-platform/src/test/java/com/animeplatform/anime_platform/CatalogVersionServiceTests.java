package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.services.admin.catalog.CatalogVersionService;
import com.animeplatform.anime_platform.services.admin.catalog.CatalogVersionServiceImpl;
import org.junit.jupiter.api.Test;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;

import java.time.Duration;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

class CatalogVersionServiceTests {

    @Test
    void localModeIncrementsOnEveryBump() {
        CatalogVersionServiceImpl service = new CatalogVersionServiceImpl(null, false, Duration.ofMillis(1));

        assertThat(service.current()).isEqualTo(1);
        assertThat(service.bump()).isEqualTo(2);
        assertThat(service.current()).isEqualTo(2);
        assertThat(service.bump()).isEqualTo(3);
    }

    @Test
    void shortTtlCacheAvoidsRedisReadOnEveryCacheKeyEvaluation() {
        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        @SuppressWarnings("unchecked")
        ValueOperations<String, String> ops = mock(ValueOperations.class);
        when(redis.opsForValue()).thenReturn(ops);
        when(ops.get(CatalogVersionService.KEY)).thenReturn("7");
        when(ops.increment(CatalogVersionService.KEY)).thenReturn(8L);

        CatalogVersionServiceImpl service =
                new CatalogVersionServiceImpl(redis, true, Duration.ofMinutes(1));

        assertThat(service.current()).isEqualTo(7);
        assertThat(service.current()).isEqualTo(7);
        assertThat(service.current()).isEqualTo(7);
        verify(ops, times(1)).get(CatalogVersionService.KEY);

        assertThat(service.bump()).isEqualTo(8);
        // Tras un bump local la caché ya tiene la versión nueva sin releer Redis.
        assertThat(service.current()).isEqualTo(8);
        verify(ops, times(1)).get(CatalogVersionService.KEY);
        verify(ops, never()).setIfAbsent(CatalogVersionService.KEY, "1");
    }
}
