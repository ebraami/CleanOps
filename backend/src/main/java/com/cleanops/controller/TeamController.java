package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.AreaRepository;
import com.cleanops.repository.CleaningTeamRepository;
import com.cleanops.repository.UserRepository;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** 1:1 paired Teams: listing, creation, update and atomic activation (BE-3A). */
@RestController
@RequestMapping("/api/v1/teams")
public class TeamController {
    private final UserRepository users;
    private final CleaningTeamRepository teams;
    private final AreaRepository areas;

    public TeamController(UserRepository users, CleaningTeamRepository teams, AreaRepository areas) {
        this.users = users;
        this.teams = teams;
        this.areas = areas;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public List<TeamResponse> list(Authentication authentication) {
        User caller = currentUser(authentication);
        List<CleaningTeam> result = switch (caller.getRole()) {
            case COMPANY_MANAGER -> teams.findByCompany_Id(companyOf(caller).getId());
            case OPERATIONS_MANAGER -> teams.findByOperationsManager_Id(caller.getId()).stream().toList();
            default -> throw forbidden("Only company and operations managers can list teams");
        };
        return result.stream()
                .sorted(Comparator.comparing(CleaningTeam::getName, Comparator.nullsLast(String.CASE_INSENSITIVE_ORDER)))
                .map(this::toResponse)
                .toList();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public TeamResponse create(Authentication authentication, @RequestBody CreateTeamRequest body) {
        User caller = requireManager(authentication);
        Company company = companyOf(caller);
        if (Boolean.FALSE.equals(company.getActive())) {
            throw conflict("Company account is deactivated");
        }
        String name = requireText(body.name(), "name", 150);
        if (body.opsManagerId() == null) throw validation("opsManagerId is required");
        if (body.maxMembers() != null) {
            if (body.maxMembers() < 1) throw validation("maxMembers must be at least 1");
            if (company.getMaxTeamMembers() != null && body.maxMembers() > company.getMaxTeamMembers()) {
                throw new ApiException("CAPACITY_EXCEEDED", HttpStatus.CONFLICT,
                        "maxMembers cannot exceed company maxTeamMembers (" + company.getMaxTeamMembers() + ")");
            }
        }
        User opsManager = freeOpsManager(body.opsManagerId(), company.getId(), null);

        CleaningTeam team = new CleaningTeam();
        team.setCompany(company);
        team.setOperationsManager(opsManager);
        team.setName(name);
        team.setMaxMembers(body.maxMembers());
        team.setActive(false);
        teams.saveAndFlush(team);
        return toResponse(team);
    }

    @PatchMapping("/{teamId}")
    @Transactional
    public TeamResponse update(Authentication authentication, @PathVariable UUID teamId,
            @RequestBody UpdateTeamRequest body) {
        User caller = requireManager(authentication);
        Company company = companyOf(caller);
        UUID companyId = company.getId();
        CleaningTeam team = ownedTeamForUpdate(teamId, companyId);

        if (body.name() != null) team.setName(requireText(body.name(), "name", 150));
        if (body.opsManagerId() != null) {
            team.setOperationsManager(freeOpsManager(body.opsManagerId(), companyId, team.getId()));
        }
        if (body.maxMembers() != null) {
            if (body.maxMembers() < 1) throw validation("maxMembers must be at least 1");
            if (company.getMaxTeamMembers() != null && body.maxMembers() > company.getMaxTeamMembers()) {
                throw new ApiException("CAPACITY_EXCEEDED", HttpStatus.CONFLICT,
                        "maxMembers cannot exceed company maxTeamMembers (" + company.getMaxTeamMembers() + ")");
            }
            if (body.maxMembers() < activeCleaners(team)) {
                throw new ApiException("CAPACITY_EXCEEDED", HttpStatus.CONFLICT,
                        "maxMembers is lower than the number of active team members");
            }
            team.setMaxMembers(body.maxMembers());
        }
        if (body.active() != null) {
            if (body.active()) {
                if (!Boolean.TRUE.equals(team.getActive())) {
                    throw validation("Use POST /api/v1/teams/{teamId}/activate to activate a team");
                }
            } else {
                team.setActive(false);
                areas.findByTeam_Id(team.getId()).ifPresent(area -> {
                    area.setActive(false);
                    areas.save(area);
                });
            }
        }
        teams.save(team);
        return toResponse(team);
    }

    @PostMapping("/{teamId}/activate")
    @Transactional
    public TeamResponse activate(Authentication authentication, @PathVariable UUID teamId) {
        User caller = requireManager(authentication);
        CleaningTeam team = ownedTeamForUpdate(teamId, companyOf(caller).getId());
        if (Boolean.FALSE.equals(team.getCompany().getActive())) {
            throw conflict("Cannot activate a team while the company is deactivated");
        }

        Area area = areas.findByTeam_Id(team.getId())
                .orElseThrow(() -> conflict("The team has no paired area yet"));
        User opsManager = team.getOperationsManager();
        if (opsManager == null || opsManager.getAccountStatus() != AccountStatus.ACTIVE) {
            throw conflict("The team's Operations Manager is not active");
        }
        long cleaners = activeCleaners(team);
        if (cleaners < 1) throw conflict("The team needs at least one active team member");
        if (team.getMaxMembers() != null && cleaners > team.getMaxMembers()) {
            throw conflict("The team has more active members than its maximum");
        }
        team.setActive(true);
        area.setActive(true);
        teams.save(team);
        areas.save(area);
        return toResponse(team);
    }

    private User freeOpsManager(UUID opsManagerId, UUID companyId, UUID ownTeamId) {
        User opsManager = users.findByIdForUpdate(opsManagerId)
                .filter(u -> u.getCompany() != null && u.getCompany().getId().equals(companyId))
                .orElseThrow(() -> notFound("Operations Manager not found"));
        if (opsManager.getRole() != Role.OPERATIONS_MANAGER) {
            throw validation("The user is not an Operations Manager");
        }
        if (opsManager.getAccountStatus() != AccountStatus.ACTIVE) {
            throw conflict("The Operations Manager account is not active");
        }
        teams.findByOperationsManager_Id(opsManagerId)
                .filter(t -> !t.getId().equals(ownTeamId))
                .ifPresent(t -> {
                    throw conflict("The Operations Manager already leads a team");
                });
        return opsManager;
    }

    private CleaningTeam ownedTeamForUpdate(UUID teamId, UUID companyId) {
        return teams.findByIdForUpdate(teamId)
                .filter(t -> t.getCompany() != null && t.getCompany().getId().equals(companyId))
                .orElseThrow(() -> notFound("Team not found"));
    }

    private long activeCleaners(CleaningTeam team) {
        return users.countByTeam_IdAndRoleAndAccountStatus(team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE);
    }

    private TeamResponse toResponse(CleaningTeam team) {
        return new TeamResponse(team.getId(), team.getCompany().getId(), team.getOperationsManager().getId(),
                team.getName(), team.getMaxMembers(), Boolean.TRUE.equals(team.getActive()),
                activeCleaners(team), team.getCreatedAt());
    }

    private User requireManager(Authentication authentication) {
        User caller = currentUser(authentication);
        if (caller.getRole() != Role.COMPANY_MANAGER) {
            throw forbidden("Only the Company Manager can manage teams");
        }
        return caller;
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

    private static String requireText(String value, String field, int maxLength) {
        if (value == null || value.isBlank()) throw validation(field + " is required");
        String trimmed = value.trim();
        if (trimmed.length() > maxLength) {
            throw validation(field + " must be at most " + maxLength + " characters");
        }
        return trimmed;
    }

    private static ApiException validation(String detail) {
        return new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST, detail);
    }

    private static ApiException conflict(String detail) {
        return new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, detail);
    }

    private static ApiException notFound(String detail) {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, detail);
    }

    private static ApiException forbidden(String detail) {
        return new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, detail);
    }

    public record CreateTeamRequest(String name, UUID opsManagerId, Integer maxMembers) {}

    public record UpdateTeamRequest(String name, UUID opsManagerId, Integer maxMembers, Boolean active) {}

    public record TeamResponse(UUID id, UUID companyId, UUID opsManagerId, String name, Integer maxMembers,
            boolean active, long activeCleanersCount, Instant createdAt) {}
}