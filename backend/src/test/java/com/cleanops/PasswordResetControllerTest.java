package com.cleanops;

import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.PasswordResetController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.security.AuthRateLimitService;
import com.cleanops.security.JwtService;
import com.cleanops.repository.UserRepository;
import com.cleanops.service.PasswordResetService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(PasswordResetController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
@TestPropertySource(properties = "cleanops.security.rate-limiting.enabled=true")
class PasswordResetControllerTest {
    @Autowired MockMvc mvc;
    @Autowired AuthRateLimitService limits;
    @MockBean PasswordResetService service;
    @MockBean UserRepository users;

    @BeforeEach void resetLimits() { limits.reset(); }

    @Test void forgotPasswordAlwaysReturnsTheGenericConfirmation() throws Exception {
        mvc.perform(post("/api/v1/auth/forgot-password").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"unknown@example.com\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.sent").value(true))
                .andExpect(jsonPath("$.message").value(
                        "If an eligible account exists for this email, a verification code has been sent."));
        verify(service).requestReset("unknown@example.com");
    }

    @Test void verificationReturnsOnlyTheOpaqueResetToken() throws Exception {
        when(service.verifyCode("person@example.com", "123456")).thenReturn("opaque-reset-token");
        mvc.perform(post("/api/v1/auth/reset-password/verify-code").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"person@example.com\",\"code\":\"123456\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.resetToken").value("opaque-reset-token"))
                .andExpect(jsonPath("$.code").doesNotExist());
    }

    @Test void resetPasswordConsumesRequestAndReturnsNoContent() throws Exception {
        mvc.perform(post("/api/v1/auth/reset-password").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"resetToken\":\"opaque-reset-token\",\"newPassword\":\"NewPassword123\"}"))
                .andExpect(status().isNoContent());
        verify(service).resetPassword("opaque-reset-token", "NewPassword123");
    }

    @Test void verifyCodeRequiresExactlySixDigits() throws Exception {
        mvc.perform(post("/api/v1/auth/reset-password/verify-code").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"person@example.com\",\"code\":\"12345\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
        verifyNoInteractions(service);
    }

    @Test void forgotPasswordIsRateLimitedPerIp() throws Exception {
        for (int i = 0; i < 5; i++) {
            mvc.perform(post("/api/v1/auth/forgot-password").contentType(MediaType.APPLICATION_JSON)
                            .content("{\"email\":\"person@example.com\"}"))
                    .andExpect(status().isOk());
        }
        mvc.perform(post("/api/v1/auth/forgot-password").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"person@example.com\"}"))
                .andExpect(status().isTooManyRequests())
                .andExpect(header().exists("Retry-After"))
                .andExpect(jsonPath("$.code").value("RATE_LIMIT_EXCEEDED"));
        verify(service, times(5)).requestReset(anyString());
    }

    @Test void verifyCodeIsRateLimitedAtFiveRequestsPerMinutePerIp() throws Exception {
        when(service.verifyCode("person@example.com", "123456")).thenReturn("opaque-reset-token");
        for (int i = 0; i < 5; i++) {
            mvc.perform(post("/api/v1/auth/reset-password/verify-code").contentType(MediaType.APPLICATION_JSON)
                            .content("{\"email\":\"person@example.com\",\"code\":\"123456\"}"))
                    .andExpect(status().isOk());
        }
        mvc.perform(post("/api/v1/auth/reset-password/verify-code").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"email\":\"person@example.com\",\"code\":\"123456\"}"))
                .andExpect(status().isTooManyRequests())
                .andExpect(header().exists("Retry-After"))
                .andExpect(jsonPath("$.code").value("RATE_LIMIT_EXCEEDED"));
        verify(service, times(5)).verifyCode(anyString(), anyString());
    }

    @Test void resetPasswordSharesAuthWriteRateLimitPerIp() throws Exception {
        for (int i = 0; i < 10; i++) {
            mvc.perform(post("/api/v1/auth/reset-password").contentType(MediaType.APPLICATION_JSON)
                            .content("{\"resetToken\":\"opaque-reset-token\",\"newPassword\":\"NewPassword123\"}"))
                    .andExpect(status().isNoContent());
        }
        mvc.perform(post("/api/v1/auth/reset-password").contentType(MediaType.APPLICATION_JSON)
                        .content("{\"resetToken\":\"opaque-reset-token\",\"newPassword\":\"NewPassword123\"}"))
                .andExpect(status().isTooManyRequests())
                .andExpect(header().exists("Retry-After"))
                .andExpect(jsonPath("$.code").value("RATE_LIMIT_EXCEEDED"));
        verify(service, times(10)).resetPassword(anyString(), anyString());
    }
}
