package com.animeplatform.anime_platform.config;

import com.animeplatform.anime_platform.repositories.AdminUserRepository;
import com.animeplatform.anime_platform.security.AdminSessionRefreshFilter;
import com.animeplatform.anime_platform.security.CsrfCookieFilter;
import com.animeplatform.anime_platform.security.JsonSecurityHandlers;
import com.animeplatform.anime_platform.security.MustChangePasswordFilter;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.ResponseCookie;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.argon2.Argon2PasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.access.intercept.AuthorizationFilter;
import org.springframework.security.web.context.SecurityContextHolderFilter;
import org.springframework.security.web.csrf.CookieCsrfTokenRepository;
import org.springframework.security.web.csrf.CsrfTokenRepository;
import org.springframework.security.web.csrf.CsrfTokenRequestAttributeHandler;
import org.springframework.security.web.csrf.CsrfFilter;

import java.util.function.Consumer;

@Configuration
@EnableMethodSecurity
public class SecurityConfig {

    @Bean
    public PasswordEncoder passwordEncoder() {
        return Argon2PasswordEncoder.defaultsForSpringSecurity_v5_8();
    }

    @Bean
    public CsrfTokenRepository csrfTokenRepository(
            @Value("${app.security.csrf.cookie-name:XSRF-TOKEN}") String cookieName,
            @Value("${app.security.csrf.header-name:X-XSRF-TOKEN}") String headerName,
            @Value("${server.servlet.session.cookie.secure:false}") boolean secureCookie
    ) {
        CookieCsrfTokenRepository repository = CookieCsrfTokenRepository.withHttpOnlyFalse();
        repository.setCookieName(cookieName);
        repository.setHeaderName(headerName);
        repository.setParameterName("_csrf");
        repository.setCookiePath("/");
        Consumer<ResponseCookie.ResponseCookieBuilder> customizer = builder -> builder
                .httpOnly(false)
                .secure(secureCookie)
                .sameSite("Lax");
        repository.setCookieCustomizer(customizer);
        return repository;
    }

    @Bean
    public SecurityFilterChain securityFilterChain(
            HttpSecurity http,
            AdminUserRepository adminUserRepository,
            CsrfTokenRepository csrfTokenRepository
    ) throws Exception {
        CsrfTokenRequestAttributeHandler csrfRequestHandler = new CsrfTokenRequestAttributeHandler();
        csrfRequestHandler.setCsrfRequestAttributeName(null);

        http
                .cors(Customizer.withDefaults())
                .csrf(csrf -> csrf
                        .csrfTokenRepository(csrfTokenRepository)
                        .csrfTokenRequestHandler(csrfRequestHandler)
                )
                .requestCache(AbstractHttpConfigurer::disable)
                .formLogin(AbstractHttpConfigurer::disable)
                .httpBasic(AbstractHttpConfigurer::disable)
                .logout(AbstractHttpConfigurer::disable)
                .sessionManagement(session -> session
                        .sessionCreationPolicy(SessionCreationPolicy.IF_REQUIRED)
                        .sessionFixation(fixation -> fixation.migrateSession())
                )
                .exceptionHandling(exceptions -> exceptions
                        .authenticationEntryPoint(JsonSecurityHandlers.authenticationEntryPoint())
                        .accessDeniedHandler(JsonSecurityHandlers.accessDeniedHandler())
                )
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers("/actuator/health", "/actuator/health/**", "/actuator/info").permitAll()
                        .requestMatchers("/actuator/**").authenticated()
                        .requestMatchers(HttpMethod.GET,
                                "/api/auth/csrf",
                                "/api/auth/bootstrap-status",
                                "/api/auth/me"
                        ).permitAll()
                        .requestMatchers(HttpMethod.POST,
                                "/api/auth/login",
                                "/api/auth/logout",
                                "/api/auth/register-primary",
                                "/api/auth/forgot-password",
                                "/api/auth/reset-password",
                                "/api/auth/change-password",
                                "/api/auth/qr/start",
                                "/api/auth/qr/poll"
                        ).permitAll()
                        .requestMatchers(HttpMethod.POST, "/api/auth/qr/approve").authenticated()
                        // La sesión pública se valida dentro de cada servicio con su
                        // propia cookie; nunca comparte el SecurityContext del admin.
                        .requestMatchers("/api/account/**").permitAll()
                        .requestMatchers("/api/admin/**").authenticated()
                        .anyRequest().permitAll()
                )
                .addFilterAfter(new CsrfCookieFilter(), CsrfFilter.class)
                .addFilterAfter(new AdminSessionRefreshFilter(adminUserRepository), SecurityContextHolderFilter.class)
                .addFilterAfter(new MustChangePasswordFilter(), AuthorizationFilter.class);

        return http.build();
    }
}
