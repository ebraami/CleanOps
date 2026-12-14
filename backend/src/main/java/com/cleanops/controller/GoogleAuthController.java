package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.User;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.GoogleTokenVerifier;
import com.cleanops.security.JwtService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.Locale;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class GoogleAuthController {

    private final UserRepository users;
    private final GoogleTokenVerifier google;
    private final JwtService jwt;

    public GoogleAuthController(UserRepository users, GoogleTokenVerifier google, JwtService jwt) {
        this.users = users;
        this.google = google;
        this.jwt = jwt;
    }

    @PostMapping("/api/v1/auth/google")
    public ResponseEntity<AuthController.AuthResponse> signIn(@Valid @RequestBody GoogleAuthRequest body) {
        var account = google.verify(body.idToken());
        String email = account.email().trim().toLowerCase(Locale.ROOT);
        User user = users.findByEmail(email).orElse(null);
        HttpStatus status = HttpStatus.OK;

        if (user == null) {
            String name = account.name() == null || account.name().isBlank()
                    ? email : account.name().trim();
            user = new User();
            user.setFullName(name.substring(0, Math.min(name.length(), 150)));
            user.setEmail(email);
            user.setAuthProvider("GOOGLE");
            user.setGoogleId(account.sub());
            users.save(user);
            status = HttpStatus.CREATED;
        } else if (!"CITIZEN".equals(user.getRole()) || !"ACTIVE".equals(user.getAccountStatus())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Google sign-in is not allowed for this account");
        }

        String token = jwt.generateToken(user.getId(), user.getEmail(), user.getRole());
        return ResponseEntity.status(status).body(new AuthController.AuthResponse(
                token, "Bearer", jwt.expiresInSeconds(), UserProfile.from(user)));
    }

    public record GoogleAuthRequest(@NotBlank @Size(min = 20) String idToken) {
    }
}