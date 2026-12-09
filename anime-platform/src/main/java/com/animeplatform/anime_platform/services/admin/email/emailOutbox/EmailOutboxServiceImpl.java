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

@Service
@RequiredArgsConstructor
public class EmailOutboxServiceImpl implements EmailOutboxService{

    private final EmailOutboxRepository repository;
    private final JsonMapper jsonMapper = JsonMapper.builder().build();

    @Transactional
    @Override
    public void enqueue(String kind, String recipient, String subject, String payload) {
        EmailOutbox email = new EmailOutbox();
        email.setKind(kind);
        email.setRecipient(recipient);
        email.setSubject(subject);
        email.setPayload(payload);
        email.setStatus(com.animeplatform.anime_platform.models.enums.EmailStatus.PENDING);
        email.setAttempts(0);
        email.setNextAttemptAt(OffsetDateTime.now());
        repository.save(email);
    }

    @Transactional
    @Override
    public void enqueuePasswordReset(AdminUser admin, Long tokenId) {
        enqueue(
                KIND_PASSWORD_RESET,
                admin.getEmail(),
                "Restablece tu contraseña de AnimeDB",
                jsonMapper.writeValueAsString(Map.of("tokenId", tokenId))
        );
    }

    @Transactional
    @Override
    public void enqueueWelcome(AdminUser admin) {
        enqueue(
                KIND_WELCOME,
                admin.getEmail(),
                "Tu cuenta de administrador de AnimeDB",
                jsonMapper.writeValueAsString(Map.of("adminId", admin.getId()))
        );
    }

    @Transactional
    @Override
    public void enqueuePasswordChanged(AdminUser admin) {
        enqueue(
                KIND_PASSWORD_CHANGED,
                admin.getEmail(),
                "Tu contraseña de AnimeDB ha cambiado",
                jsonMapper.writeValueAsString(Map.of("adminId", admin.getId()))
        );
    }
}