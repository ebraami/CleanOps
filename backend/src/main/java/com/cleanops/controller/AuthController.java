package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.User;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import com.cleanops.security.LoginAttemptService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.Locale;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final UserRepository users;
    private final PasswordEncoder encoder;
    private final JwtService jwt;
    private final LoginAttemptService attempts;

    public AuthController(UserRepository users, PasswordEncoder encoder,
                          JwtService jwt, LoginAttemptService attempts) {
        this.users = users;
        this.encoder = encoder;
        this.jwt = jwt;
        this.attempts = attempts;
    }

    @PostMapping("/register/citizen")
    public ResponseEntity<AuthResponse> register(@Valid @RequestBody CitizenRegisterRequest body) {
        String email = normalize(body.email());
        if (users.existsByEmail(email)) {
            throw new ApiException(HttpStatus.CONFLICT, "DUPLICATE_EMAIL", "Email is already registered");
        }
        User user = new User();
        user.setFullName(body.fullName().trim());
        user.setEmail(email);
        user.setPasswordHash(encoder.encode(body.password()));
        user.setPhone(body.phone() == null || body.phone().isBlank() ? null : body.phone().trim());
        users.save(user);
        return ResponseEntity.status(HttpStatus.CREATED).body(response(user));
    }

    @PostMapping("/login")
    public AuthResponse login(@Valid @RequestBody LoginRequest body) {
        String email = normalize(body.email());
        if (attempts.isBlocked(email)) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "TOO_MANY_REQUESTS",
                    "Too many failed attempts, try again later");
        }
        User user = users.findByEmail(email).orElse(null);
        if (user == null || user.getPasswordHash() == null
                || !encoder.matches(body.password(), user.getPasswordHash())) {
            attempts.recordFailure(email);
            throw new ApiException(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS",
                    "Invalid email or password");
        }
        attempts.reset(email);
        String status = user.getAccountStatus();
        if (!"ACTIVE".equals(status) && !"PENDING_APPROVAL".equals(status)) {
            throw new ApiException(HttpStatus.FORBIDDEN, status, "Account is " + status);
        }
        return response(user);
    }

    private AuthResponse response(User user) {
        return new AuthResponse(jwt.generateToken(user.getId(), user.getEmail(), user.getRole()),
                "Bearer", jwt.expiresInSeconds(), UserProfile.from(user));
    }

    private static String normalize(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    public record CitizenRegisterRequest(
            @NotBlank @Size(min = 2, max = 150) String fullName,
            @NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Size(min = 8, max = 128) String password,
            @Size(max = 30) String phone) {
    }

    public record LoginRequest(
            @NotBlank @Email String email,
            @NotBlank @Size(min = 8, max = 128) String password) {
    }

    public record AuthResponse(String accessToken, String tokenType,
                               long expiresInSeconds, UserProfile user) {
    }
}