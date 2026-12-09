package com.animeplatform.anime_platform.services.admin.audit;

import com.animeplatform.anime_platform.dtos.admin.AuditLogResponse;
import com.animeplatform.anime_platform.models.AdminAuditLog;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.repositories.AdminAuditLogRepository;
import com.animeplatform.anime_platform.repositories.AdminUserRepository;
import com.animeplatform.anime_platform.security.AdminPrincipal;
import com.animeplatform.anime_platform.security.ClientRequestInfo;
import com.animeplatform.anime_platform.security.CurrentAdmin;
import jakarta.persistence.criteria.Predicate;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.context.request.RequestContextHolder;
import org.springframework.web.context.request.ServletRequestAttributes;
import tools.jackson.databind.json.JsonMapper;

import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class AuditServiceImpl implements AuditService {

    private final AdminAuditLogRepository auditLogRepository;
    private final AdminUserRepository adminUserRepository;
    private final JsonMapper jsonMapper = JsonMapper.builder().build();

    @Transactional
    @Override
    public void record(String action, String targetType, String targetId, Map<String, ?> details) {
        AdminPrincipal principal = CurrentAdmin.find().orElse(null);
        AdminUser actor = principal == null
                ? null
                : adminUserRepository.findById(principal.id()).orElse(null);
        record(actor, action, targetType, targetId, details);
    }

    @Transactional
    @Override
    public void record(
            AdminUser actor,
            String action,
            String targetType,
            String targetId,
            Map<String, ?> details
    ) {
        HttpServletRequest request = currentRequest();
        AdminAuditLog log = new AdminAuditLog();
        log.setAdminUser(actor);
        log.setActorUsername(actor != null ? actor.getUsername() : "system");
        log.setAction(action);
        log.setTargetType(targetType);
        log.setTargetId(targetId);
        log.setDetails(serialize(details));
        log.setIpAddress(ClientRequestInfo.ip(request));
        log.setUserAgent(ClientRequestInfo.userAgent(request));
        auditLogRepository.save(log);
    }

    @Transactional(readOnly = true)
    @Override
    public Page<AuditLogResponse> search(
            String search,
            String action,
            OffsetDateTime from,
            OffsetDateTime to,
            Pageable pageable
    ) {
        Specification<AdminAuditLog> specification = (root, query, cb) -> {
            List<Predicate> predicates = new ArrayList<>();
            if (search != null && !search.isBlank()) {
                String like = "%" + search.trim().toLowerCase(Locale.ROOT) + "%";
                predicates.add(cb.or(
                        cb.like(cb.lower(root.get("actorUsername")), like),
                        cb.like(cb.lower(root.get("targetType")), like),
                        cb.like(cb.lower(root.get("targetId")), like),
                        cb.like(cb.lower(root.get("details")), like),
                        cb.like(cb.lower(root.get("ipAddress")), like)
                ));
            }
            if (action != null && !action.isBlank()) {
                predicates.add(cb.equal(root.get("action"), action.trim()));
            }
            if (from != null) {
                predicates.add(cb.greaterThanOrEqualTo(root.get("createdAt"), from));
            }
            if (to != null) {
                predicates.add(cb.lessThanOrEqualTo(root.get("createdAt"), to));
            }
            return cb.and(predicates.toArray(Predicate[]::new));
        };

        return auditLogRepository.findAll(specification, pageable).map(this::toResponse);
    }

    private AuditLogResponse toResponse(AdminAuditLog log) {
        return new AuditLogResponse(
                log.getId(),
                log.getActorUsername(),
                log.getAction(),
                log.getTargetType(),
                log.getTargetId(),
                log.getDetails(),
                log.getIpAddress(),
                log.getUserAgent(),
                log.getCreatedAt()
        );
    }

    private String serialize(Map<String, ?> details) {
        if (details == null || details.isEmpty()) {
            return null;
        }
        try {
            return jsonMapper.writeValueAsString(details);
        } catch (Exception ex) {
            return details.toString();
        }
    }

    private HttpServletRequest currentRequest() {
        if (RequestContextHolder.getRequestAttributes() instanceof ServletRequestAttributes attributes) {
            return attributes.getRequest();
        }
        return null;
    }
}
