package com.cleanops.controller;

import com.cleanops.repository.CompanyRepository;
import com.cleanops.dto.UserProfile;
import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.CleaningTeamRepository;
import com.cleanops.repository.UserRepository;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Staff listing and approval decisions for a company (BE-3A). */
@RestController
@RequestMapping("/api/v1/companies/me/staff")
public class CompanyStaffController {
    private static final List<Role> STAFF_ROLES = List.of(Role.OPERATIONS_MANAGER, Role.TEAM_MEMBER);

    private final UserRepository users;
    private final CleaningTeamRepository teams;

    private final CompanyRepository companies;

    public CompanyStaffController(UserRepository users, CleaningTeamRepository teams,
            CompanyRepository companies) {
        this.companies = companies;
        this.users = users;
        this.teams = teams;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public List<UserProfile> list(Authentication authentication,
            @RequestParam(required = false) Role role,
            @RequestParam(required = false) AccountStatus accountStatus) {
        User caller = currentUser(authentication);
        List<User> staff = switch (caller.getRole()) {
            case COMPANY_MANAGER -> users.findByCompany_IdAndRoleIn(companyOf(caller).getId(), STAFF_ROLES);
            case OPERATIONS_MANAGER -> users.findByTeam_OperationsManager_IdAndRole(caller.getId(), Role.TEAM_MEMBER);
            default -> throw forbidden("Only company and operations managers can list staff");
        };
        return staff.stream()
                .filter(u -> role == null || u.getRole() == role)
                .filter(u -> accountStatus == null || u.getAccountStatus() == accountStatus)
                .sorted(Comparator.comparing(User::getFullName, Comparator.nullsLast(String.CASE_INSENSITIVE_ORDER)))
                .map(UserProfile::from)
                .toList();
    }

    @PatchMapping("/{userId}/decision")
    @Transactional
    public UserProfile decide(Authentication authentication, @PathVariable UUID userId,
            @Valid @RequestBody DecisionRequest body) {
        User caller = currentUser(authentication);
        if (caller.getRole() != Role.COMPANY_MANAGER) {
            throw forbidden("Only the Company Manager can decide on staff");
        }
        UUID companyId = companyOf(caller).getId();
        Company company = companies.findByIdForUpdate(companyId)
                .orElseThrow(() -> notFound("No company is linked to this account"));
        if (Boolean.FALSE.equals(company.getActive())) {
            throw conflict("Cannot manage staff while the company is deactivated");
        }

        User target = users.findByIdForUpdate(userId).orElseThrow(() -> notFound("Staff member not found"));
        if (target.getCompany() == null || !target.getCompany().getId().equals(companyId)) {
            throw notFound("Staff member not found");
        }
        if (!STAFF_ROLES.contains(target.getRole())) {
            throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                    "Only Operations Managers and Team Members can be decided on");
        }
        if (target.getAccountStatus() != AccountStatus.PENDING_APPROVAL) {
            throw new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT,
                    "Only accounts pending approval can be approved or rejected");
        }

        if (body.decision() == Decision.REJECTED) {
            target.setAccountStatus(AccountStatus.REJECTED);
            target.setTeam(null);
        } else if (target.getRole() == Role.OPERATIONS_MANAGER) {
            if (body.teamId() != null) {
                throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                        "An Operations Manager cannot be assigned to a team");
            }
            target.setAccountStatus(AccountStatus.ACTIVE);
            target.setApprovedAt(Instant.now());
        } else {
            if (body.teamId() == null) {
                throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                        "A Team Member needs a teamId");
            }
            CleaningTeam team = teams.findByIdForUpdate(body.teamId())
                    .filter(t -> t.getCompany() != null && t.getCompany().getId().equals(companyId))
                    .orElseThrow(() -> notFound("Team not found"));
            if (team.getMaxMembers() != null && users.countByTeam_IdAndRoleAndAccountStatus(
                    team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE) >= team.getMaxMembers()) {
                throw new ApiException("CAPACITY_EXCEEDED", HttpStatus.CONFLICT, "The team is full");
            }
            target.setTeam(team);
            target.setAccountStatus(AccountStatus.ACTIVE);
            target.setApprovedAt(Instant.now());
        }
        users.save(target);
        return UserProfile.from(target);
    }

    @PatchMapping("/{userId}")
    @Transactional
    public UserProfile update(Authentication authentication, @PathVariable UUID userId,
            @RequestBody UpdateStaffRequest body) {
        User caller = currentUser(authentication);
        if (caller.getRole() != Role.COMPANY_MANAGER) {
            throw forbidden("Only the Company Manager can update staff");
        }
        UUID companyId = companyOf(caller).getId();
        Company company = companies.findByIdForUpdate(companyId)
                .orElseThrow(() -> notFound("No company is linked to this account"));
        if (Boolean.FALSE.equals(company.getActive())) {
            throw conflict("Cannot manage staff while the company is deactivated");
        }

        User target = users.findByIdForUpdate(userId).orElseThrow(() -> notFound("Staff member not found"));
        if (target.getCompany() == null || !target.getCompany().getId().equals(companyId)
                || !STAFF_ROLES.contains(target.getRole())) {
            throw notFound("Staff member not found");
        }
        if (body.teamId() == null && body.accountStatus() == null) {
            throw invalid("teamId or accountStatus is required");
        }
        if (body.teamId() != null && target.getRole() == Role.OPERATIONS_MANAGER) {
            throw invalid("An Operations Manager cannot be assigned to a team");
        }
        AccountStatus current = target.getAccountStatus();
        AccountStatus next = body.accountStatus() == null ? current : body.accountStatus();
        if (current != AccountStatus.ACTIVE && current != AccountStatus.SUSPENDED) {
            throw conflict("Only ACTIVE or SUSPENDED accounts can be updated");
        }
        if (next != AccountStatus.ACTIVE && next != AccountStatus.SUSPENDED) {
            throw invalid("accountStatus must be ACTIVE or SUSPENDED");
        }
        if (body.teamId() != null && next != AccountStatus.ACTIVE) {
            throw conflict("Only ACTIVE Team Members can be reassigned");
        }
        boolean reactivating = current == AccountStatus.SUSPENDED && next == AccountStatus.ACTIVE;

        if (target.getRole() == Role.OPERATIONS_MANAGER && next == AccountStatus.SUSPENDED
                && teams.findByOperationsManager_Id(target.getId())
                        .filter(t -> Boolean.TRUE.equals(t.getActive())).isPresent()) {
            throw conflict("Reassign the active team before suspending its Operations Manager");
        }
        UUID oldTeamId = target.getTeam() == null ? null : target.getTeam().getId();
        UUID newTeamId = body.teamId() != null ? body.teamId() : oldTeamId;
        if (target.getRole() == Role.TEAM_MEMBER
                && current == AccountStatus.ACTIVE
                && oldTeamId != null
                && (next == AccountStatus.SUSPENDED || (newTeamId != null && !newTeamId.equals(oldTeamId)))) {
            CleaningTeam oldTeam = teams.findByIdForUpdate(oldTeamId).orElse(null);
            if (oldTeam != null && Boolean.TRUE.equals(oldTeam.getActive())
                    && users.countByTeam_IdAndRoleAndAccountStatus(oldTeamId, Role.TEAM_MEMBER, AccountStatus.ACTIVE) <= 1) {
                throw conflict("Cannot remove or suspend the last active team member of an active team");
            }
        }
        if (reactivating) {
            int limit = target.getRole() == Role.OPERATIONS_MANAGER
                    ? company.getMaxOpsManagers() : company.getMaxTeamMembers();
            if (users.countByCompany_IdAndRoleAndAccountStatusIn(companyId, target.getRole(),
                    List.of(AccountStatus.ACTIVE, AccountStatus.PENDING_APPROVAL)) >= limit) {
                throw new ApiException("CAPACITY_EXCEEDED", HttpStatus.CONFLICT,
                        "No remaining company capacity for this role");
            }
        }

        if (target.getRole() == Role.TEAM_MEMBER && next == AccountStatus.ACTIVE && newTeamId != null
                && (reactivating || !newTeamId.equals(oldTeamId))) {
            CleaningTeam team = teams.findByIdForUpdate(newTeamId)
                    .filter(t -> t.getCompany() != null && t.getCompany().getId().equals(companyId))
                    .orElseThrow(() -> notFound("Team not found"));
            if (team.getMaxMembers() != null && users.countByTeam_IdAndRoleAndAccountStatus(
                    team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE) >= team.getMaxMembers()) {
                throw new ApiException("CAPACITY_EXCEEDED", HttpStatus.CONFLICT, "The team is full");
            }
            target.setTeam(team);
        }
        target.setAccountStatus(next);
        users.save(target);
        return UserProfile.from(target);
    }

    private User currentUser(Authentication authentication) {
        UUID id;
        try {
            id = UUID.fromString(authentication.getName());
        } catch (RuntimeException ex) {
            throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Invalid user identity");
        }
        return users.findById(id).orElseThrow(() -> notFound("User not found"));
    }

    private static Company companyOf(User caller) {
        if (caller.getCompany() == null) throw notFound("No company is linked to this account");
        return caller.getCompany();
    }

    private static ApiException notFound(String detail) {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, detail);
    }

    private static ApiException forbidden(String detail) {
        return new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, detail);
    }

    private static ApiException invalid(String detail) {
        return new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST, detail);
    }

    private static ApiException conflict(String detail) {
        return new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, detail);
    }

    public record UpdateStaffRequest(UUID teamId, AccountStatus accountStatus) {}

    public enum Decision { APPROVED, REJECTED }

    public record DecisionRequest(@NotNull Decision decision, UUID teamId) {}
}