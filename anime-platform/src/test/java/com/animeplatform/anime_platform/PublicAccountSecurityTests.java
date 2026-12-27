package com.animeplatform.anime_platform;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class PublicAccountSecurityTests {

    @Autowired
    private MockMvc mockMvc;

    @Test
    void accountEndpointsArePublicButStillRequireThePublicSession() throws Exception {
        mockMvc.perform(get("/api/account/summary"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.message").value("Inicia sesión para continuar"));
    }

    @Test
    void accountSessionNeverGrantsAccessToTheAdminApi() throws Exception {
        mockMvc.perform(get("/api/admin/admins"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void catalogRemainsPublicWithoutAnySession() throws Exception {
        mockMvc.perform(get("/api/media"))
                .andExpect(status().isOk());
    }

    @Test
    void actuatorHealthIsPublicButMetricsRequiresAuthentication() throws Exception {
        mockMvc.perform(get("/actuator/health"))
                .andExpect(status().isOk());

        mockMvc.perform(get("/actuator/metrics"))
                .andExpect(status().isUnauthorized());
    }
}
