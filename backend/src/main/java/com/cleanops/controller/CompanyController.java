package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.AreaRepository;
import com.cleanops.repository.CleaningTeamRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.Size;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Company profile, capacity guard and invite code (BE-3A). */
@RestController
@RequestMapping("/api/v1/companies/me")
public class CompanyController {
    private static final List<AccountStatus> OCCUPYING =
            List.of(AccountStatus.ACTIVE, AccountStatus.PENDING_APPROVAL);
    private static final String CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final int CODE_LENGTH = 10;
    private static final SecureRandom RANDOM = new SecureRandom();

    private final CompanyRepository companies;
    private final UserRepository users;
    private final CleaningTeamRepository teams;
    private final AreaRepository areas;

    public CompanyController(CompanyRepository companies, UserRepository users) {
        this(companies, users, null, null);
    }

    @Autowired
    public CompanyController(CompanyRepository companies, UserRepository users,
            CleaningTeamRepository teams, AreaRepository areas) {
        this.companies = companies;
        this.users = users;
        this.teams = teams;
        this.areas = areas;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public CompanyResponse get(Authentication authentication) {
        User caller = currentUser(authentication);
        if (caller.getRole() != Role.COMPANY_MANAGER && caller.getRole() != Role.OPERATIONS_MANAGER
                && caller.getRole() != Role.TEAM_MEMBER) {
            throw forbidden("Only company staff can read a company");
        }
        return view(companyOf(caller));
    }

    @PatchMapping
    @Transactional
    public CompanyResponse update(Authentication authentication, @Valid @RequestBody UpdateCompanyRequest body) {
        User caller = requireManager(authentication);
        Company company = lock(caller);

        int newOps = body.maxOpsManagers() != null ? body.maxOpsManagers() : company.getMaxOpsManagers();
        int newTm = body.maxTeamMembers() != null ? body.maxTeamMembers() : company.getMaxTeamMembers();
        long occupiedOps = users.countByCompany_IdAndRoleAndAccountStatusIn(
                company.getId(), Role.OPERATIONS_MANAGER, OCCUPYING);
        long occupiedTm = users.countByCompany_IdAndRoleAndAccountStatusIn(
                company.getId(), Role.TEAM_MEMBER, OCCUPYING);
        if (newOps < occupiedOps || newTm < occupiedTm) {
            throw new ApiException("CAPACITY_EXCEEDED", HttpStatus.CONFLICT,
                    "New limits are below the current staff count");
        }

        if (body.name() != null) company.setName(required(body.name(), "name"));
        if (body.regionName() != null) company.setRegionName(required(body.regionName(), "regionName"));
        if (body.contactEmail() != null) {
            company.setContactEmail(required(body.contactEmail(), "contactEmail").toLowerCase(Locale.ROOT));
        }
        if (body.headquartersAddress() != null) company.setHeadquartersAddress(blankToNull(body.headquartersAddress()));
        if (body.description() != null) company.setDescription(blankToNull(body.description()));
        if (body.registrationNo() != null) company.setRegistrationNo(blankToNull(body.registrationNo()));
        if (body.contactPhone() != null) company.setContactPhone(blankToNull(body.contactPhone()));
        if (body.active() != null) {
            if (Boolean.TRUE.equals(body.active()) && Boolean.FALSE.equals(company.getActive())) {
                throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN,
                        "Only a Platform Administrator can reactivate a deactivated company");
            }
            company.setActive(body.active());
            if (Boolean.FALSE.equals(body.active()) && teams != null && areas != null) {
                for (CleaningTeam t : teams.findByCompany_Id(company.getId())) {
                    if (Boolean.TRUE.equals(t.getActive())) {
                        t.setActive(false);
                        teams.save(t);
                    }
                    areas.findByTeam_Id(t.getId()).ifPresent(a -> {
                        if (Boolean.TRUE.equals(a.getActive())) {
                            a.setActive(false);
                            areas.save(a);
                        }
                    });
                }
            }
        }
        company.setMaxOpsManagers(newOps);
        company.setMaxTeamMembers(newTm);
        companies.saveAndFlush(company);
        return view(company);
    }

    @PostMapping("/invite-code/regenerate")
    @Transactional
    public InviteCodeResponse regenerate(Authentication authentication) {
        User caller = requireManager(authentication);
        Company company = lock(caller);
        String code;
        do {
            StringBuilder sb = new StringBuilder(CODE_LENGTH);
            for (int i = 0; i < CODE_LENGTH; i++) {
                sb.append(CODE_ALPHABET.charAt(RANDOM.nextInt(CODE_ALPHABET.length())));
            }
            code = sb.toString();
        } while (companies.existsByInviteCode(code));
        company.setInviteCode(code);
        companies.saveAndFlush(company);
        return new InviteCodeResponse(code);
    }

    private User requireManager(Authentication authentication) {
        User caller = currentUser(authentication);
        if (caller.getRole() != Role.COMPANY_MANAGER) {
            throw forbidden("Only the Company Manager can do this");
        }
        return caller;
    }

    private Company lock(User caller) {
        Company own = companyOf(caller);
        return companies.findByIdForUpdate(own.getId()).orElseThrow(CompanyController::noCompany);
    }

    private static Company companyOf(User caller) {
        if (caller.getCompany() == null) throw noCompany();
        return caller.getCompany();
    }

    private User currentUser(Authentication authentication) {
        UUID id;
        try {
            id = UUID.fromString(authentication.getName());
        } catch (RuntimeException ex) {
            throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Invalid user identity");
        }
        return users.findById(id).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "User not found"));
    }

    private static String blankToNull(String value) {
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    private static String required(String value, String field) {
        String trimmed = value.trim();
        if (trimmed.length() < 2) {
            throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST, field + " must not be blank");
        }
        return trimmed;
    }

    private static ApiException noCompany() {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "No company is linked to this account");
    }

    private static ApiException forbidden(String detail) {
        return new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, detail);
    }

    private static CompanyResponse view(Company c) {
        return new CompanyResponse(c.getId(),
                c.getApplication() == null ? null : c.getApplication().getId(),
                c.getManager() == null ? null : c.getManager().getId(),
                c.getName(), c.getRegionName(), c.getHeadquartersAddress(), c.getDescription(),
                c.getRegistrationNo(), c.getContactEmail(), c.getContactPhone(), c.getInviteCode(),
                c.getMaxOpsManagers(), c.getMaxTeamMembers(), c.getActive(), c.getCreatedAt());
    }

    public record CompanyResponse(UUID id, UUID applicationId, UUID managerUserId, String name,
            String regionName, String headquartersAddress, String description, String registrationNo,
            String contactEmail, String contactPhone, String inviteCode, Integer maxOpsManagers,
            Integer maxTeamMembers, Boolean active, Instant createdAt) {}

    public record InviteCodeResponse(String inviteCode) {}

    public record UpdateCompanyRequest(
            @Size(max = 180) String name,
            @Size(max = 120) String regionName,
            @Size(max = 255) String headquartersAddress,
            @Size(max = 2000) String description,
            @Size(max = 100) String registrationNo,
            @Email @Size(max = 255) String contactEmail,
            @Size(max = 30) String contactPhone,
            @Min(1) @Max(500) Integer maxOpsManagers,
            @Min(1) @Max(5000) Integer maxTeamMembers,
            Boolean active) {}
}