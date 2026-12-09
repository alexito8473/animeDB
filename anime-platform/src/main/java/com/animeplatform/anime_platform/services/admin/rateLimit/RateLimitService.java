package com.animeplatform.anime_platform.services.admin.rateLimit;

import java.time.Duration;


public interface RateLimitService {

    boolean tryAcquire(String key, int limit, Duration window);

    long current(String key);

}
