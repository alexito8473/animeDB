package com.animeplatform.anime_platform.services.admin.admin;

import com.animeplatform.anime_platform.dtos.admin.*;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import java.util.List;

public interface AdminService {

    String SUPER_ADMIN = "SUPER_ADMIN";
    String ADMIN_PRIMARY = "ADMIN_PRIMARY";

    Page<AdminResponse> list(String search, String roleCode, Boolean active, Pageable pageable);

    AdminResponse get(Long id);

    List<RoleResponse> assignableRoles();

    OneTimePasswordResponse create(CreateAdminRequest request);

    AdminResponse update(Long id, UpdateAdminRequest request);

    AdminResponse deactivate(Long id);

    AdminResponse activate(Long id);

    OneTimePasswordResponse resetPassword(Long id, boolean mustChangePassword);
}
