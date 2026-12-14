package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.User;
import com.cleanops.repository.UserRepository;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import java.util.Map;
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
    public UserProfile me(Authentication auth) {
        return UserProfile.from(current(auth));
    }

    @PatchMapping("/api/v1/users/me")
    public UserProfile update(Authentication auth, @Valid @RequestBody UpdateRequest body) {
        User user = current(auth);
        if (body.fullName() != null) {
            user.setFullName(body.fullName().trim());
        }
        if (body.phone() != null) {
            user.setPhone(body.phone().isBlank() ? null : body.phone().trim());
        }
        return UserProfile.from(users.save(user));
    }

    @DeleteMapping("/api/v1/users/me")
    public ResponseEntity<Void> delete(Authentication auth) {
        User user = current(auth);
        if (!"CITIZEN".equals(user.getRole())) {
            throw new ApiException(HttpStatus.FORBIDDEN, "FORBIDDEN",
                    "Only citizens can delete their account");
        }
        user.setAccountStatus("DELETED");
        user.setFullName("Deleted User");
        user.setEmail("deleted-" + user.getId() + "@deleted.invalid");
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

    private User current(Authentication auth) {
        User user = auth == null ? null : users.findByEmail(auth.getName()).orElse(null);
        if (user == null) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", "Missing or invalid token");
        }
        String status = user.getAccountStatus();
        if (!"ACTIVE".equals(status) && !"PENDING_APPROVAL".equals(status)) {
            throw new ApiException(HttpStatus.FORBIDDEN, status, "Account is " + status);
        }
        return user;
    }

    public record UpdateRequest(@Size(min = 2, max = 150) String fullName,
                                @Size(max = 30) String phone) {
    }
}