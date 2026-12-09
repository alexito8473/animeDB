package com.animeplatform.anime_platform.services.admin.email.emailOutbox;

import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.models.EmailOutbox;
import com.animeplatform.anime_platform.repositories.EmailOutboxRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.json.JsonMapper;

import java.time.OffsetDateTime;
import java.util.Map;

public interface EmailOutboxService {

    String KIND_PASSWORD_RESET = "PASSWORD_RESET";
    String KIND_WELCOME = "WELCOME";
    String KIND_PASSWORD_CHANGED = "PASSWORD_CHANGED";

    void enqueue(String kind, String recipient, String subject, String payload);
    void enqueuePasswordReset(AdminUser admin, Long tokenId);
    void enqueueWelcome(AdminUser admin);
    void enqueuePasswordChanged(AdminUser admin);
}
