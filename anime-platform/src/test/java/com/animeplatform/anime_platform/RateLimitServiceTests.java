package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.services.admin.rateLimit.RateLimitServiceImpl;
import org.junit.jupiter.api.Test;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.RedisScript;

import java.time.Duration;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class RateLimitServiceTests {

    @Test
    void localFallbackLimitsWithinWindowAndResetsAfterExpiry() throws InterruptedException {
        RateLimitServiceImpl service = new RateLimitServiceImpl(null, false);

        assertThat(service.tryAcquire("login:ip", 2, Duration.ofMillis(80))).isTrue();
        assertThat(service.tryAcquire("login:ip", 2, Duration.ofMillis(80))).isTrue();
        assertThat(service.tryAcquire("login:ip", 2, Duration.ofMillis(80))).isFalse();
        assertThat(service.current("login:ip")).isEqualTo(3);

        Thread.sleep(120);

        assertThat(service.current("login:ip")).isZero();
        assertThat(service.tryAcquire("login:ip", 2, Duration.ofMillis(80))).isTrue();
    }

    @Test
    void redisPathUsesSingleAtomicScriptCallAndHonoursTheLimit() {
        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        @SuppressWarnings("unchecked")
        RedisScript<Long> anyScript = any(RedisScript.class);
        when(redis.execute(anyScript, anyList(), any(Object[].class))).thenReturn(1L, 2L, 3L);

        RateLimitServiceImpl service = new RateLimitServiceImpl(redis, true);

        assertThat(service.tryAcquire("register:ip", 2, Duration.ofSeconds(60))).isTrue();
        assertThat(service.tryAcquire("register:ip", 2, Duration.ofSeconds(60))).isTrue();
        assertThat(service.tryAcquire("register:ip", 2, Duration.ofSeconds(60))).isFalse();
    }

    @Test
    void redisFailureFallsBackToLocalCounter() {
        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        when(redis.execute(any(RedisScript.class), anyList(), any(Object[].class)))
                .thenThrow(new RuntimeException("redis down"));

        RateLimitServiceImpl service = new RateLimitServiceImpl(redis, true);

        assertThat(service.tryAcquire("login:ip", 1, Duration.ofMinutes(1))).isTrue();
        assertThat(service.tryAcquire("login:ip", 1, Duration.ofMinutes(1))).isFalse();
    }
}
