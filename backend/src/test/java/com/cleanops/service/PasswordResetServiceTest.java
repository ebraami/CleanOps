package com.cleanops.service;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import com.cleanops.exception.ApiException;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.AuthProvider;
import com.cleanops.model.PasswordResetToken;
import com.cleanops.model.User;
import com.cleanops.repository.PasswordResetTokenRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.LoginAttemptService;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.time.Duration;
import java.time.Instant;
import java.util.HexFormat;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.security.crypto.password.PasswordEncoder;

class PasswordResetServiceTest {
    private static final String EMAIL = "local@example.com";
    private static final UUID USER_ID = UUID.randomUUID();

    @Test void forgotPasswordIsSilentForUnknownGoogleAndDeletedAccounts() {
        Fixture f = fixture();
        User google = user(AuthProvider.GOOGLE, AccountStatus.ACTIVE);
        User deleted = user(AuthProvider.LOCAL, AccountStatus.DELETED);
        when(f.users.findByEmail("google@example.com")).thenReturn(Optional.of(google));
        when(f.users.findByEmail("deleted@example.com")).thenReturn(Optional.of(deleted));

        f.service.requestReset("missing@example.com");
        f.service.requestReset(" GOOGLE@example.com ");
        f.service.requestReset("deleted@example.com");

        verify(f.tokens, never()).save(any());
        verifyNoInteractions(f.sender);
    }

    @Test void forgotPasswordSwallowsMailDeliveryErrorsWithoutBreakingAntiEnumeration() {
        Fixture f = fixture();
        User local = user(AuthProvider.LOCAL, AccountStatus.ACTIVE);
        when(f.users.findByEmail(EMAIL)).thenReturn(Optional.of(local));
        when(f.tokens.findByUser_IdAndUsedAtIsNull(USER_ID)).thenReturn(List.of());
        doThrow(new IllegalStateException("SMTP unavailable"))
                .when(f.sender).sendResetCode(eq(EMAIL), anyString());

        assertDoesNotThrow(() -> f.service.requestReset(EMAIL));
        verify(f.tokens).save(any(PasswordResetToken.class));
    }

    @Test void forgotPasswordStoresOnlyOtpHashAndInvalidatesPreviousTokens() throws Exception {
        Fixture f = fixture();
        User local = user(AuthProvider.LOCAL, AccountStatus.ACTIVE);
        when(f.users.findByEmail(EMAIL)).thenReturn(Optional.of(local));
        PasswordResetToken previous = new PasswordResetToken();
        when(f.tokens.findByUser_IdAndUsedAtIsNull(USER_ID)).thenReturn(List.of(previous));

        f.service.requestReset("  LOCAL@EXAMPLE.COM ");

        ArgumentCaptor<PasswordResetToken> captor = ArgumentCaptor.forClass(PasswordResetToken.class);
        verify(f.tokens).save(captor.capture());
        PasswordResetToken saved = captor.getValue();
        ArgumentCaptor<String> code = ArgumentCaptor.forClass(String.class);
        verify(f.sender).sendResetCode(eq(EMAIL), code.capture());
        assertTrue(code.getValue().matches("\\d{6}"));
        assertEquals(hash(code.getValue()), saved.getOtpHash());
        assertNotEquals(code.getValue(), saved.getOtpHash());
        assertEquals(10, Duration.between(saved.getCreatedAt(), saved.getExpiresAt()).toMinutes());
        assertNotNull(previous.getUsedAt());
    }

    @Test void wrongOtpIncrementsAttemptsAndRevokesAtFive() {
        Fixture f = fixture();
        User local = user(AuthProvider.LOCAL, AccountStatus.ACTIVE);
        PasswordResetToken token = validOtp(local, "123456");
        when(f.users.findByEmail(EMAIL)).thenReturn(Optional.of(local));
        when(f.tokens.findFirstByUser_IdAndUsedAtIsNullAndResetTokenHashIsNullOrderByCreatedAtDesc(USER_ID))
                .thenReturn(Optional.of(token));

        for (int attempt = 1; attempt <= 5; attempt++) {
            assertInvalid(() -> f.service.verifyCode(EMAIL, "000000"));
            assertEquals(attempt, token.getAttempts());
        }
        assertNotNull(token.getUsedAt());
    }

    @Test void expiredOtpIsRejected() {
        Fixture f = fixture();
        User local = user(AuthProvider.LOCAL, AccountStatus.ACTIVE);
        PasswordResetToken token = validOtp(local, "123456");
        token.setExpiresAt(Instant.now().minusSeconds(1));
        when(f.users.findByEmail(EMAIL)).thenReturn(Optional.of(local));
        when(f.tokens.findFirstByUser_IdAndUsedAtIsNullAndResetTokenHashIsNullOrderByCreatedAtDesc(USER_ID))
                .thenReturn(Optional.of(token));

        assertInvalid(() -> f.service.verifyCode(EMAIL, "123456"));
        assertEquals(0, token.getAttempts());
    }

    @Test void verifiedResetTokenChangesPasswordAndCanOnlyBeUsedOnce() {
        Fixture f = fixture();
        User local = user(AuthProvider.LOCAL, AccountStatus.ACTIVE);
        PasswordResetToken token = validOtp(local, "123456");
        when(f.users.findByEmail(EMAIL)).thenReturn(Optional.of(local));
        when(f.tokens.findFirstByUser_IdAndUsedAtIsNullAndResetTokenHashIsNullOrderByCreatedAtDesc(USER_ID))
                .thenReturn(Optional.of(token));
        when(f.tokens.findFirstByResetTokenHashAndUsedAtIsNullAndExpiresAtAfter(any(), any()))
                .thenAnswer(inv -> token.getResetTokenHash() != null && token.getUsedAt() == null
                        ? Optional.of(token) : Optional.empty());
        when(f.passwords.encode("NewPassword123")).thenReturn("bcrypt-hash");

        String resetToken = f.service.verifyCode(EMAIL, "123456");
        assertNotEquals("123456", resetToken);
        assertEquals(hash(resetToken), token.getResetTokenHash());

        f.service.resetPassword(resetToken, "NewPassword123");

        assertEquals("bcrypt-hash", local.getPasswordHash());
        assertNotNull(token.getUsedAt());
        verify(f.attempts).reset(EMAIL);
        assertInvalid(() -> f.service.resetPassword(resetToken, "NewPassword123"));
    }

    private static Fixture fixture() {
        UserRepository users = mock(UserRepository.class);
        PasswordResetTokenRepository tokens = mock(PasswordResetTokenRepository.class);
        PasswordEncoder passwords = mock(PasswordEncoder.class);
        OtpEmailSender sender = mock(OtpEmailSender.class);
        LoginAttemptService attempts = mock(LoginAttemptService.class);
        return new Fixture(new PasswordResetService(users, tokens, passwords, sender, attempts),
                users, tokens, passwords, sender, attempts);
    }

    private static User user(AuthProvider provider, AccountStatus status) {
        User user = new User();
        user.setId(USER_ID);
        user.setEmail(EMAIL);
        user.setAuthProvider(provider);
        user.setAccountStatus(status);
        return user;
    }

    private static PasswordResetToken validOtp(User user, String code) {
        PasswordResetToken token = new PasswordResetToken();
        token.setUser(user);
        token.setOtpHash(hash(code));
        token.setCreatedAt(Instant.now());
        token.setExpiresAt(Instant.now().plus(Duration.ofMinutes(10)));
        return token;
    }

    private static String hash(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (java.security.NoSuchAlgorithmException ex) {
            throw new AssertionError(ex);
        }
    }

    private static void assertInvalid(org.junit.jupiter.api.function.Executable action) {
        ApiException ex = assertThrows(ApiException.class, action);
        assertEquals("INVALID_RESET_CODE", ex.getCode());
    }

    private record Fixture(PasswordResetService service, UserRepository users,
            PasswordResetTokenRepository tokens, PasswordEncoder passwords,
            OtpEmailSender sender, LoginAttemptService attempts) {}
}
