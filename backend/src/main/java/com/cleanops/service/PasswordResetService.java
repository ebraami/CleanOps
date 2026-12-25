package com.cleanops.service;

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
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Locale;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class PasswordResetService {
    private static final Logger log = LoggerFactory.getLogger(PasswordResetService.class);
    private static final Duration TOKEN_LIFETIME = Duration.ofMinutes(10);
    private static final int MAX_OTP_ATTEMPTS = 5;
    private final UserRepository users;
    private final PasswordResetTokenRepository tokens;
    private final PasswordEncoder passwords;
    private final OtpEmailSender emailSender;
    private final LoginAttemptService loginAttempts;
    private final SecureRandom random = new SecureRandom();

    public PasswordResetService(UserRepository users, PasswordResetTokenRepository tokens,
            PasswordEncoder passwords, OtpEmailSender emailSender, LoginAttemptService loginAttempts) {
        this.users = users;
        this.tokens = tokens;
        this.passwords = passwords;
        this.emailSender = emailSender;
        this.loginAttempts = loginAttempts;
    }

    @Transactional
    public void requestReset(String email) {
        String normalized = normalize(email);
        Optional<User> eligible = users.findByEmail(normalized)
                .filter(user -> user.getAuthProvider() == AuthProvider.LOCAL)
                .filter(user -> user.getAccountStatus() != AccountStatus.DELETED);
        if (eligible.isEmpty()) return;

        User user = eligible.get();
        Instant now = Instant.now();
        tokens.findByUser_IdAndUsedAtIsNull(user.getId()).forEach(token -> token.setUsedAt(now));
        String code = String.format(Locale.ROOT, "%06d", random.nextInt(1_000_000));
        PasswordResetToken token = new PasswordResetToken();
        token.setUser(user);
        token.setOtpHash(sha256(code));
        token.setAttempts(0);
        token.setCreatedAt(now);
        token.setExpiresAt(now.plus(TOKEN_LIFETIME));
        tokens.save(token);
        try {
            emailSender.sendResetCode(normalized, code);
        } catch (RuntimeException ex) {
            // Preserve the anti-enumeration response when mail delivery is unavailable.
            log.warn("OTP email delivery failed ({}): {}", ex.getClass().getSimpleName(), ex.getMessage());
        }
    }

    @Transactional(noRollbackFor = ApiException.class)
    public String verifyCode(String email, String code) {
        String normalized = normalize(email);
        User user = users.findByEmail(normalized)
                .filter(account -> account.getAuthProvider() == AuthProvider.LOCAL)
                .filter(account -> account.getAccountStatus() != AccountStatus.DELETED)
                .orElseThrow(PasswordResetService::invalidCode);
        PasswordResetToken token = tokens
                .findFirstByUser_IdAndUsedAtIsNullAndResetTokenHashIsNullOrderByCreatedAtDesc(user.getId())
                .orElseThrow(PasswordResetService::invalidCode);
        Instant now = Instant.now();
        if (token.getUsedAt() != null || token.getExpiresAt() == null || !token.getExpiresAt().isAfter(now)
                || token.getAttempts() >= MAX_OTP_ATTEMPTS) {
            throw invalidCode();
        }
        if (!constantTimeHashMatch(token.getOtpHash(), code)) {
            int attempts = token.getAttempts() + 1;
            token.setAttempts(attempts);
            if (attempts >= MAX_OTP_ATTEMPTS) token.setUsedAt(now);
            tokens.save(token);
            throw invalidCode();
        }

        byte[] resetBytes = new byte[32];
        random.nextBytes(resetBytes);
        String resetToken = Base64.getUrlEncoder().withoutPadding().encodeToString(resetBytes);
        token.setResetTokenHash(sha256(resetToken));
        tokens.save(token);
        return resetToken;
    }

    @Transactional
    public void resetPassword(String resetToken, String newPassword) {
        String hashed = sha256(resetToken);
        PasswordResetToken token = tokens
                .findFirstByResetTokenHashAndUsedAtIsNullAndExpiresAtAfter(hashed, Instant.now())
                .filter(candidate -> constantTimeHashMatch(candidate.getResetTokenHash(), resetToken))
                .orElseThrow(PasswordResetService::invalidCode);
        User user = token.getUser();
        if (user.getAuthProvider() != AuthProvider.LOCAL || user.getAccountStatus() == AccountStatus.DELETED) {
            throw invalidCode();
        }
        user.setPasswordHash(passwords.encode(newPassword));
        users.save(user);
        token.setUsedAt(Instant.now());
        tokens.save(token);
        loginAttempts.reset(normalize(user.getEmail()));
    }

    private static boolean constantTimeHashMatch(String storedHash, String suppliedValue) {
        if (storedHash == null || suppliedValue == null) return false;
        return MessageDigest.isEqual(storedHash.getBytes(StandardCharsets.US_ASCII),
                sha256(suppliedValue).getBytes(StandardCharsets.US_ASCII));
    }

    private static String sha256(String value) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256")
                    .digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 is unavailable", ex);
        }
    }

    private static String normalize(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private static ApiException invalidCode() {
        return new ApiException("INVALID_RESET_CODE", HttpStatus.BAD_REQUEST,
                "The verification code or reset token is invalid or expired");
    }
}
