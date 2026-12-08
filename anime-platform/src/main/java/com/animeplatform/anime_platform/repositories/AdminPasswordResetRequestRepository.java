package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.AdminPasswordResetRequest;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.time.OffsetDateTime;
import java.util.Optional;

@Repository
public interface AdminPasswordResetRequestRepository extends JpaRepository<AdminPasswordResetRequest, Long> {

    long countByAdminUserIdAndRequestedAtAfter(Long adminUserId, OffsetDateTime after);

    long countByIpAddressAndRequestedAtAfter(String ipAddress, OffsetDateTime after);

    Optional<AdminPasswordResetRequest> findFirstByAdminUserIdOrderByRequestedAtDesc(Long adminUserId);

    Optional<AdminPasswordResetRequest> findFirstByIpAddressOrderByRequestedAtDesc(String ipAddress);
}
