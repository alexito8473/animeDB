package com.animeplatform.anime_platform.controllers.admin;

import com.animeplatform.anime_platform.dtos.admin.AdminResponse;
import com.animeplatform.anime_platform.dtos.admin.CreateAdminRequest;
import com.animeplatform.anime_platform.dtos.admin.OneTimePasswordResponse;
import com.animeplatform.anime_platform.dtos.admin.PageResponse;
import com.animeplatform.anime_platform.dtos.admin.ResetAdminPasswordRequest;
import com.animeplatform.anime_platform.dtos.admin.RoleResponse;
import com.animeplatform.anime_platform.dtos.admin.UpdateAdminRequest;
import com.animeplatform.anime_platform.services.admin.admin.AdminService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

@RestController
@RequestMapping("/api/admin/admins")
@RequiredArgsConstructor
@PreAuthorize("hasAuthority('ADMIN_MANAGE')")
public class AdminAdminsController {

    private final AdminService adminService;

    @GetMapping
    public PageResponse<AdminResponse> list(
            @RequestParam(required = false) String search,
            @RequestParam(required = false) String role,
            @RequestParam(required = false) Boolean active,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size
    ) {
        int safeSize = Math.min(Math.max(size, 1), 100);
        Page<AdminResponse> result = adminService.list(
                search,
                role,
                active,
                PageRequest.of(Math.max(page, 0), safeSize, Sort.by(Sort.Direction.ASC, "username"))
        );
        return PageResponse.from(result, admin -> admin);
    }

    @GetMapping("/roles")
    public List<RoleResponse> roles() {
        return adminService.assignableRoles();
    }

    @GetMapping("/{id}")
    public AdminResponse get(@PathVariable Long id) {
        return adminService.get(id);
    }

    @PostMapping
    public OneTimePasswordResponse create(@Valid @RequestBody CreateAdminRequest request) {
        return adminService.create(request);
    }

    @PutMapping("/{id}")
    public AdminResponse update(@PathVariable Long id, @Valid @RequestBody UpdateAdminRequest request) {
        return adminService.update(id, request);
    }

    @PostMapping("/{id}/activate")
    public AdminResponse activate(@PathVariable Long id) {
        return adminService.activate(id);
    }

    @PostMapping("/{id}/deactivate")
    public AdminResponse deactivate(@PathVariable Long id) {
        return adminService.deactivate(id);
    }

    @PostMapping("/{id}/reset-password")
    public OneTimePasswordResponse resetPassword(
            @PathVariable Long id,
            @RequestBody(required = false) ResetAdminPasswordRequest request
    ) {
        boolean mustChange = request != null && request.mustChangePassword();
        return adminService.resetPassword(id, mustChange);
    }
}
