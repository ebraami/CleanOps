package com.cleanops.controller;

import com.cleanops.model.User;
import com.fasterxml.jackson.annotation.JsonInclude;
import java.time.Instant;
import java.util.UUID;

@JsonInclude(JsonInclude.Include.ALWAYS)
public record UserProfile(UUID id, String fullName, String email, String phone,
                          String authProvider, String role, String accountStatus,
                          UUID companyId, UUID teamId, Instant approvedAt) {

    public static UserProfile from(User u) {
        return new UserProfile(u.getId(), u.getFullName(), u.getEmail(), u.getPhone(),
                u.getAuthProvider(), u.getRole(), u.getAccountStatus(),
                u.getCompanyId(), u.getTeamId(), u.getApprovedAt());
    }
}
