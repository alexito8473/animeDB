package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.EmailOutbox;
import com.animeplatform.anime_platform.models.enums.EmailStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;

@Repository
public interface EmailOutboxRepository extends JpaRepository<EmailOutbox, Long> {

    @Query(value = """
            SELECT *
              FROM email_outbox
             WHERE status IN ('PENDING', 'FAILED')
               AND next_attempt_at <= NOW()
             ORDER BY id
             LIMIT :limit
             FOR UPDATE SKIP LOCKED
            """, nativeQuery = true)
    List<EmailOutbox> findDueForUpdate(@Param("limit") int limit);

    long countByStatus(EmailStatus status);
}
