package com.animeplatform.anime_platform.scheduler.admin.email;

import com.animeplatform.anime_platform.services.admin.email.emailOutboxWorker.EmailOutboxWorker;
import lombok.RequiredArgsConstructor;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
@ConditionalOnProperty(name = "app.mail.outbox.enabled", havingValue = "true", matchIfMissing = true)
public class EmailOutboxScheduler {

    private final EmailOutboxWorker worker;

    @Scheduled(
            fixedDelayString = "${app.mail.outbox.interval-ms:15000}",
            initialDelayString = "${app.mail.outbox.initial-delay-ms:10000}"
    )
    public void process() {
        worker.processDue();
    }
}
