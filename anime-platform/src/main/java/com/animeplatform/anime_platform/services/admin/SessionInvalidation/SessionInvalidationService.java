package com.animeplatform.anime_platform.services.admin.sessionInvalidation;

public interface SessionInvalidationService {

    void invalidateAllFor(String username, String exceptSessionId);

    void invalidateAllFor(Long adminUserId);
}
