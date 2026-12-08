package com.animeplatform.anime_platform.repositories;

import com.animeplatform.anime_platform.models.AdminUser;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.JpaSpecificationExecutor;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;

@Repository
public interface AdminUserRepository extends JpaRepository<AdminUser, Long>, JpaSpecificationExecutor<AdminUser> {

    Optional<AdminUser> findByUsernameIgnoreCase(String username);

    Optional<AdminUser> findByEmailIgnoreCase(String email);

    Optional<AdminUser> findByUsernameIgnoreCaseOrEmailIgnoreCase(String username, String email);

    boolean existsByUsernameIgnoreCase(String username);

    boolean existsByEmailIgnoreCase(String email);

    boolean existsByRole_Code(String roleCode);

    boolean existsByRole_CodeAndActiveTrue(String roleCode);

    long countByRole_CodeAndActiveTrue(String roleCode);

    List<AdminUser> findAllByRole_CodeOrderByIdAsc(String roleCode);
}
