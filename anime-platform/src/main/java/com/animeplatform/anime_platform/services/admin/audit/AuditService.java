package com.animeplatform.anime_platform.services.admin.audit;

import com.animeplatform.anime_platform.dtos.admin.AuditLogResponse;
import com.animeplatform.anime_platform.models.AdminUser;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import java.time.OffsetDateTime;
import java.util.Map;

public interface AuditService {

    void record(String action,
                String targetType,
                String targetId,
                Map<String, ?> details);

    void record(AdminUser actor,
                String action,
                String targetType,
                String targetId,
                Map<String, ?> details
    );

    Page<AuditLogResponse> search(
            String search,
            String action,
            OffsetDateTime from,
            OffsetDateTime to,
            Pageable pageable
    );
}
