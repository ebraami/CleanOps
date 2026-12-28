package com.cleanops.controller;

import com.cleanops.dto.AuthResponse;
import com.cleanops.dto.UserProfile;
import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Endpoints missing from the existing onboarding implementation. */
@RestController
@Validated
public class OnboardingController {
    private static final String CODE_ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
    private static final int CODE_LENGTH = 10;
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final int MAX_BCRYPT_BYTES = 72;

    private final CompanyRepository companies;
    private final UserRepository users;
    private final ApplicationRepository applications;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public OnboardingController(CompanyRepository companies, UserRepository users,
            ApplicationRepository applications, PasswordEncoder passwordEncoder,
            JwtService jwtService) {
        this.companies = companies;
        this.users = users;
        this.applications = applications;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    @GetMapping("/api/v1/auth/invite-code/validate")
    @Transactional(readOnly = true)
    public InviteCodeValidation validateInviteCode(@RequestParam String code) {
        String normalized = code == null ? "" : code.trim().toUpperCase(Locale.ROOT);
        if (normalized.length() < 4 || normalized.length() > 32) {
            throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                    "Invite code must be between 4 and 32 characters");
        }
        Company company = companies.findByInviteCode(normalized)
                .filter(c -> Boolean.TRUE.equals(c.getActive()))
                .filter(c -> c.getApplication() != null
                        && c.getApplication().getStatus() == ApplicationStatus.APPROVED)
                .orElseThrow(() -> new ApiException("INVALID_INVITE_CODE", HttpStatus.NOT_FOUND,
                        "Invite code is invalid or the company is not approved"));
        long opsUsed = countStaff(company.getId(), Role.OPERATIONS_MANAGER);
        long teamUsed = countStaff(company.getId(), Role.TEAM_MEMBER);
        int opsLeft = Math.max(0, company.getMaxOpsManagers() - (int) opsUsed);
        int teamLeft = Math.max(0, company.getMaxTeamMembers() - (int) teamUsed);
        boolean valid = opsLeft > 0 || teamLeft > 0;
        return new InviteCodeValidation(valid, valid ? company.getId() : null,
                valid ? company.getName() : null, opsLeft, teamLeft);
    }

    @PostMapping("/api/v1/auth/register/company-application")
    @Transactional
    public ResponseEntity<CompanyApplicationCreated> registerCompany(
            @Valid @RequestBody CompanyApplicationRequest request) {
        if (request.password().getBytes(StandardCharsets.UTF_8).length > MAX_BCRYPT_BYTES) {
            throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                    "Password must be at most 72 bytes");
        }
        String email = request.email().trim().toLowerCase(Locale.ROOT);
        if (users.existsByEmail(email)) {
            throw new ApiException("DUPLICATE_EMAIL", HttpStatus.CONFLICT, "Email is already registered");
        }

        User manager = new User();
        manager.setFullName(request.fullName().trim());
        manager.setEmail(email);
        manager.setPasswordHash(passwordEncoder.encode(request.password()));
        manager.setPhone(request.phone());
        manager.setAuthProvider(AuthProvider.LOCAL);
        manager.setRole(Role.COMPANY_MANAGER);
        manager.setAccountStatus(AccountStatus.PENDING_APPROVAL);
        manager = users.save(manager);

        CompanyApplication application = new CompanyApplication();
        application.setApplicantUser(manager);
        application.setCompanyName(request.companyName().trim());
        application.setRegionName(request.regionName().trim());
        application.setHeadquartersAddress(request.headquartersAddress());
        application.setDescription(request.description());
        application.setRegistrationNo(request.registrationNo());
        application.setContactEmail(request.contactEmail().trim().toLowerCase(Locale.ROOT));
        application.setContactPhone(request.contactPhone());
        application.setMaxOpsManagers(request.maxOpsManagers());
        application.setMaxTeamMembers(request.maxTeamMembers());
        application.setStatus(ApplicationStatus.PENDING);
        application = applications.save(application);

        Company company = new Company();
        company.setApplication(application);
        company.setManager(manager);
        company.setName(request.companyName().trim());
        company.setRegionName(request.regionName().trim());
        company.setHeadquartersAddress(request.headquartersAddress());
        company.setDescription(request.description());
        company.setRegistrationNo(request.registrationNo());
        company.setContactEmail(request.contactEmail().trim().toLowerCase(Locale.ROOT));
        company.setContactPhone(request.contactPhone());
        company.setInviteCode(generateInviteCode());
        company.setMaxOpsManagers(request.maxOpsManagers());
        company.setMaxTeamMembers(request.maxTeamMembers());
        company.setActive(false); // Invite codes become usable after company approval.
        company = companies.save(company);
        manager.setCompany(company);
        manager = users.save(manager);

        AuthResponse auth = jwtService.createAuthResponse(manager);
        var summary = new ApplicationSummary(application.getId(), application.getStatus().name(),
                application.getCompanyName(), application.getSubmittedAt());
        return ResponseEntity.status(HttpStatus.CREATED).body(new CompanyApplicationCreated(
                auth.accessToken(), auth.tokenType(), auth.expiresInSeconds(), auth.user(), summary));
    }

    @GetMapping("/api/v1/applications/me")
    @Transactional(readOnly = true)
    public ApplicationDetails getMyApplication(Authentication authentication) {
        UUID userId = authenticatedUserId(authentication);
        CompanyApplication application = applications.findFirstByApplicantUser_IdOrderBySubmittedAtDesc(userId)
                .orElseThrow(() -> new ApiException("APPLICATION_NOT_FOUND", HttpStatus.NOT_FOUND,
                        "No company application was found for this account"));
        return new ApplicationDetails(application.getId(), application.getStatus().name(),
                application.getCompanyName(), application.getRegionName(), application.getSubmittedAt(),
                application.getReviewedAt(), application.getRejectionReason());
    }

    @PostMapping("/api/v1/applications/me/withdraw")
    @Transactional
    public ApplicationDetails withdrawMyApplication(Authentication authentication) {
        UUID userId = authenticatedUserId(authentication);
        CompanyApplication latest = applications.findFirstByApplicantUser_IdOrderBySubmittedAtDesc(userId)
                .orElseThrow(() -> new ApiException("APPLICATION_NOT_FOUND", HttpStatus.NOT_FOUND,
                        "No company application was found for this account"));
        CompanyApplication application = applications.findByIdForUpdate(latest.getId())
                .orElse(latest);
        if (application.getStatus() != ApplicationStatus.PENDING) {
            throw new ApiException("APPLICATION_NOT_PENDING", HttpStatus.CONFLICT,
                    "Only a pending application can be withdrawn");
        }
        application.setStatus(ApplicationStatus.WITHDRAWN);
        applications.save(application);
        User manager = application.getApplicantUser();
        manager.setAccountStatus(AccountStatus.REJECTED); // There is no WITHDRAWN account status in the schema.
        Company company = manager.getCompany();
        if (company != null) {
            company.setActive(false);
            releaseCompanyName(company, "withdrawn");
            companies.save(company);
        }
        users.save(manager);
        return new ApplicationDetails(application.getId(), application.getStatus().name(),
                application.getCompanyName(), application.getRegionName(), application.getSubmittedAt(),
                application.getReviewedAt(), application.getRejectionReason());
    }

    private static void releaseCompanyName(Company company, String suffix) {
        if (company.getId() == null || company.getName() == null || company.getName().contains(" [" + suffix + "-")) {
            return;
        }
        String tag = " [" + suffix + "-" + company.getId().toString().substring(0, 8) + "]";
        int maxBase = Math.max(1, 180 - tag.length());
        String base = company.getName().length() > maxBase ? company.getName().substring(0, maxBase) : company.getName();
        company.setName(base + tag);
    }

    private long countStaff(UUID companyId, Role role) {
        return users.countByCompany_IdAndRoleAndAccountStatusIn(companyId, role,
                List.of(AccountStatus.ACTIVE, AccountStatus.PENDING_APPROVAL));
    }

    private static UUID authenticatedUserId(Authentication authentication) {
        try {
            return UUID.fromString(authentication.getName());
        } catch (RuntimeException ex) {
            throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Invalid user identity in token");
        }
    }

    private String generateInviteCode() {
        String code;
        do {
            StringBuilder sb = new StringBuilder(CODE_LENGTH);
            for (int i = 0; i < CODE_LENGTH; i++) {
                sb.append(CODE_ALPHABET.charAt(RANDOM.nextInt(CODE_ALPHABET.length())));
            }
            code = sb.toString();
        } while (companies.existsByInviteCode(code));
        return code;
    }

    public record InviteCodeValidation(boolean valid, UUID companyId, String companyName,
                                       int remainingOpsManagers, int remainingTeamMembers) {}

    public record ApplicationSummary(UUID id, String status, String companyName, Instant submittedAt) {}

    public record ApplicationDetails(UUID id, String status, String companyName, String regionName,
                                    Instant submittedAt, Instant reviewedAt, String rejectionReason) {}

    public record CompanyApplicationCreated(String accessToken, String tokenType, long expiresInSeconds,
                                            UserProfile user, ApplicationSummary application) {}

    public record CompanyApplicationRequest(
            @NotBlank @Size(min = 2, max = 150) String fullName,
            @NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Size(min = 8, max = 72) String password,
            @Size(max = 30) String phone,
            @NotBlank @Size(min = 2, max = 180) String companyName,
            @NotBlank @Size(min = 2, max = 120) String regionName,
            @Size(max = 255) String headquartersAddress,
            @Size(max = 2000) String description,
            @Size(max = 100) String registrationNo,
            @NotBlank @Email @Size(max = 255) String contactEmail,
            @Size(max = 30) String contactPhone,
            @jakarta.validation.constraints.Min(1) @jakarta.validation.constraints.Max(500) int maxOpsManagers,
            @jakarta.validation.constraints.Min(1) @jakarta.validation.constraints.Max(5000) int maxTeamMembers) {
        public CompanyApplicationRequest {
            fullName = fullName == null ? null : fullName.trim();
            email = email == null ? null : email.trim();
            phone = phone == null || phone.isBlank() ? null : phone.trim();
            companyName = companyName == null ? null : companyName.trim();
            regionName = regionName == null ? null : regionName.trim();
            headquartersAddress = headquartersAddress == null || headquartersAddress.isBlank() ? null : headquartersAddress.trim();
            description = description == null || description.isBlank() ? null : description.trim();
            registrationNo = registrationNo == null || registrationNo.isBlank() ? null : registrationNo.trim();
            contactEmail = contactEmail == null ? null : contactEmail.trim();
            contactPhone = contactPhone == null || contactPhone.isBlank() ? null : contactPhone.trim();
        }
    }
}
