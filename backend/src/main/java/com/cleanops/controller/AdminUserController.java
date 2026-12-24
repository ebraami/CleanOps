package com.cleanops.controller;

import com.cleanops.dto.UserProfile;
import com.cleanops.exception.ApiException;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.Role;
import com.cleanops.model.User;
import com.cleanops.repository.CleaningTeamRepository;
import com.cleanops.repository.UserRepository;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Platform admin suspension and reactivation of user accounts (BE-5B). */
@RestController
@RequestMapping("/api/v1/admin/users")
public class AdminUserController {
    private final UserRepository users;
    private final CleaningTeamRepository teams;

    public AdminUserController(UserRepository users, CleaningTeamRepository teams) {
        this.users = users;
        this.teams = teams;
    }

    @PatchMapping("/{userId}/status")
    @Transactional
    public UserProfile setStatus(Authentication authentication, @PathVariable UUID userId,
            @Valid @RequestBody StatusRequest body) {
        AdminStatsController.requireAdmin(authentication);
        AccountStatus next = body.accountStatus();
        if (next != AccountStatus.ACTIVE && next != AccountStatus.SUSPENDED) {
            throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                    "accountStatus must be ACTIVE or SUSPENDED");
        }
        if (next == AccountStatus.SUSPENDED && userId.toString().equals(authentication.getName())) {
            throw conflict("You cannot suspend your own account");
        }
        User target = users.findById(userId).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "User not found"));
        if (target.getAccountStatus() != AccountStatus.ACTIVE
                && target.getAccountStatus() != AccountStatus.SUSPENDED) {
            throw conflict("Only ACTIVE or SUSPENDED accounts can be changed");
        }
        if (next == AccountStatus.SUSPENDED && target.getRole() == Role.OPERATIONS_MANAGER
                && teams.findByOperationsManager_Id(userId)
                        .filter(t -> Boolean.TRUE.equals(t.getActive())).isPresent()) {
            throw conflict("Reassign the active team before suspending its Operations Manager");
        }
        target.setAccountStatus(next);
        users.save(target);
        return UserProfile.from(target);
    }

    private static ApiException conflict(String detail) {
        return new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, detail);
    }

    public record StatusRequest(@NotNull AccountStatus accountStatus) {}
}
