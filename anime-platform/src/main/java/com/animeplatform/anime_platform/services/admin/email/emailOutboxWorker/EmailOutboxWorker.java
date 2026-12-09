package com.animeplatform.anime_platform.services.admin.email.emailOutboxWorker;

public interface EmailOutboxWorker {

    int MAX_ATTEMPTS = 8;

    void processDue();
}
