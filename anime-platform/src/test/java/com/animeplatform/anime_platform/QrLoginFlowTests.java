package com.animeplatform.anime_platform;

import com.animeplatform.anime_platform.dtos.account.AccountRegisterRequest;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.security.AdminPrincipal;
import com.animeplatform.anime_platform.services.account.auth.AccountAuthService;
import com.jayway.jsonpath.JsonPath;
import jakarta.servlet.http.Cookie;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockCookie;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.mock.web.MockHttpSession;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.authentication;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.csrf;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@AutoConfigureMockMvc
class QrLoginFlowTests extends AdminTestSupport {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private AccountAuthService accountAuthService;

    @Test
    void accountQrLoginRequiresApprovalAndCreatesTheSessionOnlyOnce() throws Exception {
        MockCookie accountCookie = registerAccount("qr-user@example.test");
        MvcResult start = mockMvc.perform(post("/api/account/auth/qr/start")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"rememberMe\":true}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.qrData").value(containsString("type=account")))
                .andExpect(jsonPath("$.pollIntervalMillis").value(1500))
                .andReturn();
        String ticket = read(start, "$.ticket");
        String claimToken = read(start, "$.claimToken");
        String qrData = read(start, "$.qrData");

        mockMvc.perform(post("/api/account/auth/qr/poll")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(pollBody(ticket, claimToken)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PENDING"))
                .andExpect(jsonPath("$.session").doesNotExist());

        mockMvc.perform(post("/api/account/auth/qr/approve")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qr\":\"" + qrData + "\"}"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/account/auth/qr/approve")
                        .with(csrf())
                        .cookie(new Cookie(accountCookie.getName(), accountCookie.getValue()))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qr\":\"" + qrData + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CONFIRMED"));

        MvcResult poll = mockMvc.perform(post("/api/account/auth/qr/poll")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(pollBody(ticket, claimToken)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CONFIRMED"))
                .andExpect(jsonPath("$.session.email").value("qr-user@example.test"))
                .andExpect(header().string(HttpHeaders.SET_COOKIE, containsString("ANIMEDB_ACCOUNT_SESSION=")))
                .andReturn();

        MockCookie sessionCookie = MockCookie.parse(poll.getResponse().getHeader(HttpHeaders.SET_COOKIE));
        mockMvc.perform(get("/api/account/auth/me")
                        .cookie(new Cookie(sessionCookie.getName(), sessionCookie.getValue())))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value("qr-user@example.test"));

        mockMvc.perform(post("/api/account/auth/qr/poll")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(pollBody(ticket, claimToken)))
                .andExpect(status().isBadRequest());
    }

    @Test
    void adminQrLoginRequiresAnAdminToApproveAndCreatesAnAdminSession() throws Exception {
        AdminUser admin = createAdmin("qr-admin", "SUPER_ADMIN", true, false);
        MvcResult start = mockMvc.perform(post("/api/auth/qr/start")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"rememberMe\":false}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.qrData").value(containsString("type=admin")))
                .andReturn();
        String ticket = read(start, "$.ticket");
        String claimToken = read(start, "$.claimToken");
        String qrData = read(start, "$.qrData");

        mockMvc.perform(post("/api/auth/qr/approve")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qr\":\"" + qrData + "\"}"))
                .andExpect(status().isUnauthorized());

        mockMvc.perform(post("/api/auth/qr/approve")
                        .with(csrf())
                        .with(authentication(authFor(admin)))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qr\":\"" + qrData + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CONFIRMED"));

        MvcResult poll = mockMvc.perform(post("/api/auth/qr/poll")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(pollBody(ticket, claimToken)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("CONFIRMED"))
                .andExpect(jsonPath("$.session.username").value("qr-admin"))
                .andReturn();

        MockHttpSession session = (MockHttpSession) poll.getRequest().getSession(false);
        assertThat(session).isNotNull();
        mockMvc.perform(get("/api/auth/me").session(session))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.username").value("qr-admin"));
        assertThat(auditCount("LOGIN_SUCCESS")).isEqualTo(1);
        assertThat(reload(admin).getLastLoginAt()).isNotNull();

        mockMvc.perform(post("/api/auth/qr/poll")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(pollBody(ticket, claimToken)))
                .andExpect(status().isBadRequest());
    }

    @Test
    void qrCodesCannotCrossBetweenAccountAndAdminSessions() throws Exception {
        AdminUser admin = createAdmin("qr-cross", "SUPER_ADMIN", true, false);
        MockCookie accountCookie = registerAccount("qr-cross@example.test");

        MvcResult adminStart = mockMvc.perform(post("/api/auth/qr/start")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isOk())
                .andReturn();
        String adminQr = read(adminStart, "$.qrData");
        mockMvc.perform(post("/api/account/auth/qr/approve")
                        .with(csrf())
                        .cookie(new Cookie(accountCookie.getName(), accountCookie.getValue()))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qr\":\"" + adminQr + "\"}"))
                .andExpect(status().isBadRequest());

        MvcResult accountStart = mockMvc.perform(post("/api/account/auth/qr/start")
                        .with(csrf())
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{}"))
                .andExpect(status().isOk())
                .andReturn();
        String accountQr = read(accountStart, "$.qrData");
        mockMvc.perform(post("/api/auth/qr/approve")
                        .with(csrf())
                        .with(authentication(authFor(admin)))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"qr\":\"" + accountQr + "\"}"))
                .andExpect(status().isBadRequest());
    }

    private MockCookie registerAccount(String email) {
        MockHttpServletResponse response = new MockHttpServletResponse();
        accountAuthService.register(
                new AccountRegisterRequest(email, PASSWORD, "Usuario QR", false),
                request(),
                response
        );
        return MockCookie.parse(response.getHeaders(HttpHeaders.SET_COOKIE).iterator().next());
    }

    private UsernamePasswordAuthenticationToken authFor(AdminUser admin) {
        AdminPrincipal principal = authenticateAs(admin);
        return new UsernamePasswordAuthenticationToken(
                principal,
                null,
                principal.getAuthorities()
        );
    }

    private String pollBody(String ticket, String claimToken) {
        return "{\"ticket\":\"" + ticket + "\",\"claimToken\":\"" + claimToken + "\"}";
    }

    private String read(MvcResult result, String path) throws Exception {
        return JsonPath.read(result.getResponse().getContentAsString(), path);
    }
}
