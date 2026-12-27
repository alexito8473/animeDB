package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.models.Account;
import com.animeplatform.anime_platform.repositories.AccountRepository;
import com.animeplatform.anime_platform.services.account.session.AccountSessionServiceImpl;
import jakarta.servlet.http.Cookie;
import org.junit.jupiter.api.Test;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

import java.time.Duration;
import java.util.HashMap;
import java.util.Map;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

class AccountSessionServiceTests {

    @Test
    void opaqueTokenIsHashedBeforeBeingStoredInRedis() {
        AccountRepository accounts = mock(AccountRepository.class);
        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        @SuppressWarnings("unchecked")
        ValueOperations<String, String> ops = mock(ValueOperations.class);
        Map<String, String> redisStore = new HashMap<>();

        when(redis.opsForValue()).thenReturn(ops);
        doAnswer(invocation -> {
            redisStore.put(invocation.getArgument(0), invocation.getArgument(1));
            return null;
        }).when(ops).set(anyString(), anyString(), any(Duration.class));
        when(ops.get(anyString())).thenAnswer(invocation -> redisStore.get(invocation.getArgument(0)));
        when(redis.delete(anyString())).thenAnswer(invocation -> redisStore.remove(invocation.getArgument(0)) != null);

        Account account = new Account();
        account.setId(42L);
        account.setSessionVersion(0);
        when(accounts.findById(42L)).thenReturn(Optional.of(account));

        AccountSessionServiceImpl service = new AccountSessionServiceImpl(
                accounts,
                redis,
                true,
                Duration.ofHours(8),
                Duration.ofDays(30),
                "ANIMEDB_ACCOUNT_SESSION",
                false
        );

        MockHttpServletResponse response = new MockHttpServletResponse();
        service.createSession(account, false, new MockHttpServletRequest(), response);

        String setCookie = response.getHeader(HttpHeaders.SET_COOKIE);
        assertThat(setCookie).isNotNull();
        String token = setCookie.split(";", 2)[0].split("=", 2)[1];
        assertThat(token).hasSize(64);

        assertThat(redisStore).hasSize(1);
        String storedKey = redisStore.keySet().iterator().next();
        assertThat(storedKey).startsWith("animedb:account:session:");
        assertThat(storedKey).doesNotContain(token);
        assertThat(storedKey.substring("animedb:account:session:".length())).hasSize(64);

        MockHttpServletRequest nextRequest = new MockHttpServletRequest() {
            @Override
            public Cookie[] getCookies() {
                return new Cookie[]{new Cookie("ANIMEDB_ACCOUNT_SESSION", token)};
            }
        };

        assertThat(service.resolve(nextRequest)).contains(account);

        service.clearSession(nextRequest, new MockHttpServletResponse());
        assertThat(redisStore).isEmpty();
        assertThat(service.resolve(nextRequest)).isEmpty();
    }
}
