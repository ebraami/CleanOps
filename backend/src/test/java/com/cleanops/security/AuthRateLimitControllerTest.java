package com.cleanops.security;

import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.options;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.AuthController;
import com.cleanops.controller.GoogleAuthController;
import com.cleanops.controller.OnboardingController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import java.util.Optional;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(controllers = {
        AuthController.class,
        GoogleAuthController.class,
        OnboardingController.class
})
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
@TestPropertySource(properties = "cleanops.security.rate-limiting.enabled=true")
class AuthRateLimitControllerTest {

    @Autowired MockMvc mockMvc;
    @Autowired AuthRateLimitService rateLimitService;

    @MockBean UserRepository users;
    @MockBean CompanyRepository companies;
    @MockBean ApplicationRepository applications;
    @MockBean LoginAttemptService loginAttemptService;
    @MockBean GoogleTokenVerifier googleTokenVerifier;

    @BeforeEach
    void resetState() {
        rateLimitService.reset();
        when(companies.findByInviteCode(anyString())).thenReturn(Optional.empty());
        when(users.findByEmail(anyString())).thenReturn(Optional.empty());
    }

    @Test
    void inviteCodeValidateBlocksSixthRequestPerIpWith429ProblemDetail() throws Exception {
        for (int i = 0; i < 5; i++) {
            mockMvc.perform(get("/api/v1/auth/invite-code/validate")
                            .param("code", "NOPE")
                            .header("X-Forwarded-For", "203.0.113.10, 172.18.0.2"))
                    .andExpect(status().isNotFound());
        }

        // 6th call from same client IP (different proxy hop) must hit 429 RATE_LIMIT_EXCEEDED.
        mockMvc.perform(get("/api/v1/auth/invite-code/validate")
                        .param("code", "NOPE")
                        .header("X-Forwarded-For", "203.0.113.10, 10.0.0.9"))
                .andExpect(status().isTooManyRequests())
                .andExpect(header().exists("Retry-After"))
                .andExpect(content().contentTypeCompatibleWith("application/problem+json"))
                .andExpect(jsonPath("$.code").value("RATE_LIMIT_EXCEEDED"));

        // Different client IP still proceeds normally.
        mockMvc.perform(get("/api/v1/auth/invite-code/validate")
                        .param("code", "NOPE")
                        .header("X-Forwarded-For", "203.0.113.20, 172.18.0.2"))
                .andExpect(status().isNotFound());
    }

    @Test
    void authWriteEndpointsBlockEleventhRequestInOneMinuteUsingRemoteAddrFallback() throws Exception {
        String[] paths = {
                "/api/v1/auth/login",
                "/api/v1/auth/google",
                "/api/v1/auth/register/citizen",
                "/api/v1/auth/register/staff",
                "/api/v1/auth/register/company-application"
        };

        for (int i = 0; i < 10; i++) {
            String path = paths[i % paths.length];
            int httpStatus = mockMvc.perform(post(path)
                            .contentType(APPLICATION_JSON)
                            .content("{}")
                            .with(req -> {
                                req.setRemoteAddr("198.51.100.77");
                                return req;
                            }))
                    .andReturn()
                    .getResponse()
                    .getStatus();
            assertNotEquals(429, httpStatus);
        }

        // 11th request from same IP must return 429 RATE_LIMIT_EXCEEDED.
        mockMvc.perform(post("/api/v1/auth/login")
                        .contentType(APPLICATION_JSON)
                        .content("{\"email\":\"x@cleanops.test\",\"password\":\"Password123\"}")
                        .with(req -> {
                            req.setRemoteAddr("198.51.100.77");
                            return req;
                        }))
                .andExpect(status().isTooManyRequests())
                .andExpect(header().exists("Retry-After"))
                .andExpect(content().contentTypeCompatibleWith("application/problem+json"))
                .andExpect(jsonPath("$.code").value("RATE_LIMIT_EXCEEDED"));

        // Encoded path /api/v1/auth/%6cogin must NOT bypass the rate limiter (#146).
        mockMvc.perform(post(java.net.URI.create("/api/v1/auth/%6cogin"))
                        .contentType(APPLICATION_JSON)
                        .content("{\"email\":\"x@cleanops.test\",\"password\":\"Password123\"}")
                        .with(req -> {
                            req.setRemoteAddr("198.51.100.77");
                            return req;
                        }))
                .andExpect(status().isTooManyRequests())
                .andExpect(jsonPath("$.code").value("RATE_LIMIT_EXCEEDED"));

        // OPTIONS preflight is never throttled.
        mockMvc.perform(options("/api/v1/auth/login")
                        .header("Origin", "http://localhost:3000")
                        .header("Access-Control-Request-Method", "POST")
                        .with(req -> {
                            req.setRemoteAddr("198.51.100.77");
                            return req;
                        }))
                .andExpect(status().isOk());
    }
}
