package com.cleanops.controller;

import com.cleanops.model.User;
import com.cleanops.repository.UserRepository;
import com.fasterxml.jackson.annotation.JsonInclude;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.authentication.AnonymousAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class UserController {

    private final UserRepository userRepository;

    public UserController(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    // Protected: needs "Authorization: Bearer <token>" (checked by JwtAuthenticationFilter)
    @GetMapping("/api/v1/users/me")
    public ResponseEntity<?> me(Authentication authentication) {
        if (authentication == null || authentication instanceof AnonymousAuthenticationToken) {
            return unauthorized("Missing or invalid token");
        }
        // The filter stores the email (JWT subject) as the principal name
        User user = userRepository.findByEmail(authentication.getName()).orElse(null);
        if (user == null) {
            return unauthorized("User no longer exists");
        }
        Long companyId = user.getCompany() == null ? null : user.getCompany().getId();
        Long teamId = user.getTeam() == null ? null : user.getTeam().getId();
        return ResponseEntity.ok(new MeResponse(
                user.getId(),
                user.getName(),
                user.getEmail(),
                user.getRole(),
                user.getAccountStatus(),
                companyId,
                teamId));
    }

    // Public health probe
    @GetMapping("/health")
    public Map<String, String> health() {
        return Map.of("status", "UP");
    }

    private static ResponseEntity<ApiError> unauthorized(String message) {
        HttpStatus status = HttpStatus.UNAUTHORIZED;
        return ResponseEntity.status(status)
                .body(new ApiError(status.value(), status.getReasonPhrase(), message));
    }

    // Always send every key (companyId / teamId are null for citizens) so Flutter sees a fixed shape
    @JsonInclude(JsonInclude.Include.ALWAYS)
    public record MeResponse(UUID id, String name, String email, String role,
                             String accountStatus, Long companyId, Long teamId) {
    }

    // Single error shape for the whole API: { status, error, message }
    public record ApiError(int status, String error, String message) {
    }
}
