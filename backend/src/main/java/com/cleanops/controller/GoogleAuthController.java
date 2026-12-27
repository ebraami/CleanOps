
package com.cleanops.controller;

import com.cleanops.dto.AuthResponse;
import com.cleanops.exception.ApiException;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.AuthProvider;
import com.cleanops.model.Role;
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
    public ResponseEntity<AuthResponse> signIn(@Valid @RequestBody GoogleAuthRequest body) {
        var account = google.verify(body.idToken());
        if (account.sub() == null || account.sub().isBlank()) {
            throw new ApiException("INVALID_GOOGLE_TOKEN", HttpStatus.UNAUTHORIZED, "Invalid Google token");
        }
        String email = account.email().trim().toLowerCase(Locale.ROOT);
        User user = users.findByGoogleId(account.sub()).orElseGet(() -> users.findByEmail(email).orElse(null));
        HttpStatus status = HttpStatus.OK;

        if (user == null) {
            String name = account.name() == null || account.name().isBlank()
                    ? email : account.name().trim();

            user = new User();
            user.setFullName(name.substring(0, Math.min(name.length(), 150)));
            user.setEmail(email);
            user.setAuthProvider(AuthProvider.GOOGLE);
            user.setGoogleId(account.sub());
            user.setRole(Role.CITIZEN);
            user.setAccountStatus(AccountStatus.ACTIVE);

            user = users.save(user);
            status = HttpStatus.CREATED;
        } else if (user.getRole() != Role.CITIZEN
                || user.getAccountStatus() != AccountStatus.ACTIVE) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN,
                    "Google sign-in is not allowed for this account");
        } else if (user.getGoogleId() != null && !user.getGoogleId().equals(account.sub())) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN,
                    "Google account does not match linked identity");
        } else if (user.getGoogleId() == null) {
            user.setGoogleId(account.sub());
            user = users.save(user);
        }

        return ResponseEntity.status(status).body(jwt.createAuthResponse(user));
    }

    public record GoogleAuthRequest(@NotBlank @Size(min = 20) String idToken) {
    }
}
