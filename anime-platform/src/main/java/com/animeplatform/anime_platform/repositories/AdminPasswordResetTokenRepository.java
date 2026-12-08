package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.AdminPasswordResetToken;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.OffsetDateTime;
import java.util.Optional;

@Repository
public interface AdminPasswordResetTokenRepository extends JpaRepository<AdminPasswordResetToken, Long> {

    Optional<AdminPasswordResetToken> findByTokenHash(String tokenHash);

    Optional<AdminPasswordResetToken> findFirstByAdminUserIdAndUsedAtIsNullAndTokenHashIsNotNullOrderByCreatedAtDesc(Long adminUserId);

    @Modifying
    @Query("""
            update AdminPasswordResetToken t
               set t.usedAt = :now
             where t.adminUser.id = :adminUserId
               and t.usedAt is null
            """)
    int invalidateAllForAdmin(@Param("adminUserId") Long adminUserId, @Param("now") OffsetDateTime now);
}
