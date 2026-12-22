package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.dtos.account.AccountRegisterRequest;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.security.AdminPrincipal;
import jakarta.servlet.http.Cookie;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.web.MockCookie;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.authentication;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@AutoConfigureMockMvc
class AdminAccountSecurityTests extends AdminTestSupport {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private com.animeplatform.anime_platform.services.account.auth.AccountAuthService accountAuthService;

    @Test
    void accountManagementIsOnlyAvailableToSuperAdminAndPrimaryAdmin() throws Exception {
        AdminUser superAdmin = createAdmin("acc-super", "SUPER_ADMIN", true, false);
        AdminUser primary = createAdmin("acc-primary", "ADMIN_PRIMARY", true, false);
        AdminUser admin = createAdmin("acc-admin", "ADMIN", true, false);
        AdminUser editor = createAdmin("acc-editor", "EDITOR", true, false);

        mockMvc.perform(get("/api/admin/accounts")
                        .with(authentication(authFor(superAdmin))))
                .andExpect(status().isOk());

        mockMvc.perform(get("/api/admin/accounts")
                        .with(authentication(authFor(primary))))
                .andExpect(status().isOk());

        mockMvc.perform(get("/api/admin/accounts")
                        .with(authentication(authFor(admin))))
                .andExpect(status().isForbidden());

        mockMvc.perform(get("/api/admin/accounts")
                        .with(authentication(authFor(editor))))
                .andExpect(status().isForbidden());
    }

    @Test
    void accountManagementRequiresAnAdminSessionEvenWithAPublicAccountCookie() throws Exception {
        mockMvc.perform(get("/api/admin/accounts"))
                .andExpect(status().isUnauthorized());

        MockHttpServletResponse registerResponse = new MockHttpServletResponse();
        accountAuthService.register(
                new AccountRegisterRequest(
                        "publico@example.test",
                        "Zx9!mQ2#vL7@pR4$",
                        "Público",
                        false
                ),
                request(),
                registerResponse
        );
        MockCookie mockCookie = MockCookie.parse(
                registerResponse.getHeaders(HttpHeaders.SET_COOKIE).iterator().next()
        );

        mockMvc.perform(get("/api/admin/accounts")
                        .cookie(new Cookie(mockCookie.getName(), mockCookie.getValue())))
                .andExpect(status().isUnauthorized());
    }

    private UsernamePasswordAuthenticationToken authFor(AdminUser admin) {
        AdminPrincipal principal = authenticateAs(admin);
        return new UsernamePasswordAuthenticationToken(
                principal,
                null,
                principal.getAuthorities()
        );
    }
}
