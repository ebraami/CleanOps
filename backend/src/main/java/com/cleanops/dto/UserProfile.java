package com.cleanops.dto;

import com.cleanops.model.User;
import java.time.Instant;
import java.util.UUID;

public record UserProfile(
        UUID id,
        String fullName,
        String email,
        String phone,
        String authProvider,
        String role,
        String accountStatus,
        UUID companyId,
        String companyName,
        UUID teamId,
        String teamName,
        Boolean teamActive,
        Instant approvedAt) {

    public static UserProfile from(User user) {
        return new UserProfile(
                user.getId(),
                user.getFullName(),
                user.getEmail(),
                user.getPhone(),
                user.getAuthProvider().name(),
                user.getRole().name(),
                user.getAccountStatus().name(),
                user.getCompany() == null ? null : user.getCompany().getId(),
                user.getCompany() == null ? null : user.getCompany().getName(),
                user.getTeam() == null ? null : user.getTeam().getId(),
                user.getTeam() == null ? null : user.getTeam().getName(),
                user.getTeam() == null ? null : Boolean.TRUE.equals(user.getTeam().getActive()),
                user.getApprovedAt());
    }
}
