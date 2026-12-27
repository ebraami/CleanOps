
package com.cleanops.controller;

import org.springframework.transaction.annotation.Transactional;
import com.cleanops.dto.UserProfile;
import com.cleanops.exception.ApiException;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.Role;
import com.cleanops.model.User;
import com.cleanops.repository.UserRepository;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

@RestController
public class UserController {
    private final UserRepository users;

    public UserController(UserRepository users) {
        this.users = users;
    }

    @GetMapping("/api/v1/users/me")
    @Transactional(readOnly = true)
    public UserProfile me(Authentication authentication) {
        return UserProfile.from(current(authentication));
    }

    @PatchMapping("/api/v1/users/me")
    @Transactional
    public UserProfile update(
            Authentication authentication,
            @Valid @RequestBody UpdateRequest body) {
        User user = current(authentication);

        if (body.fullName() != null) {
            String trimmed = body.fullName().trim();
            if (trimmed.length() < 2) {
                throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                        "Full name must be at least 2 non-space characters");
            }
            user.setFullName(trimmed);
        }
        if (body.phone() != null) {
            user.setPhone(body.phone().isBlank() ? null : body.phone().trim());
        }

        return UserProfile.from(users.save(user));
    }

    @DeleteMapping("/api/v1/users/me")
    @Transactional
    public ResponseEntity<Void> delete(Authentication authentication) {
        User user = current(authentication);

        if (user.getRole() != Role.CITIZEN) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN,
                    "Only citizens can delete their account");
        }

        user.setAccountStatus(AccountStatus.DELETED);
        user.setFullName("Deleted User");
        user.setEmail("deleted_" + user.getId() + "@anonymized.local");
        user.setPhone(null);
        user.setGoogleId(null);
        user.setPasswordHash(null);

        users.save(user);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/health")
    public Map<String, String> health() {
        return Map.of("status", "UP");
    }

    private User current(Authentication authentication) {
        UUID userId;
        try {
            userId = UUID.fromString(authentication.getName());
        } catch (RuntimeException ex) {
            throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED,
                    "Invalid user identity in token");
        }

        User user = users.findById(userId)
                .orElseThrow(() -> new ApiException(
                        "NOT_FOUND", HttpStatus.NOT_FOUND, "User no longer exists"));

        if (user.getAccountStatus() != AccountStatus.ACTIVE
                && user.getAccountStatus() != AccountStatus.PENDING_APPROVAL) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN,
                    "Account is " + user.getAccountStatus());
        }

        return user;
    }

    public record UpdateRequest(
            @Size(min = 2, max = 150) String fullName,
            @Size(max = 30) String phone) {
    }
}
