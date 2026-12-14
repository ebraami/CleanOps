package com.cleanops.controller;

import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.Application;
import com.cleanops.model.Company;
import com.cleanops.model.User;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/applications")
public class ApplicationController {

    private static final long DEFAULT_EXPIRES_IN_SECONDS = 3600L;

    private final ApplicationRepository applicationRepository;
    private final CompanyRepository companyRepository;
    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public ApplicationController(
            ApplicationRepository applicationRepository,
            CompanyRepository companyRepository,
            UserRepository userRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService) {
        this.applicationRepository = applicationRepository;
        this.companyRepository = companyRepository;
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    @PostMapping("/company")
    @Transactional
    public ResponseEntity<?> submitCompanyApplication(
            @Valid @RequestBody CompanyApplicationRequest body,
            HttpServletRequest request) {
        String email = body.email().trim().toLowerCase(Locale.ROOT);
        if (userRepository.existsByEmail(email)) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.CONFLICT,
                    "DUPLICATE_EMAIL",
                    "An account with this email already exists",
                    null);
        }

        User manager = new User();
        manager.setFullName(body.fullName().trim());
        manager.setEmail(email);
        manager.setPasswordHash(passwordEncoder.encode(body.password()));
        manager.setAuthProvider("LOCAL");
        manager.setRole("COMPANY_MANAGER");
        manager.setAccountStatus("PENDING_APPROVAL");
        manager.setPhone(trimOrNull(body.phone()));
        User savedManager = userRepository.save(manager);

        Application app = new Application();
        app.setApplicantUser(savedManager);
        app.setCompanyName(body.companyName().trim());
        app.setRegionName(body.regionName().trim());
        app.setHeadquartersAddress(trimOrNull(body.headquartersAddress()));
        app.setDescription(trimOrNull(body.description()));
        app.setRegistrationNo(trimOrNull(body.registrationNo()));
        app.setContactEmail(body.contactEmail().trim().toLowerCase(Locale.ROOT));
        app.setContactPhone(trimOrNull(body.contactPhone()));
        app.setMaxOpsManagers(body.maxOpsManagers());
        app.setMaxTeamMembers(body.maxTeamMembers());
        app.setStatus("PENDING");
        Application savedApp = applicationRepository.save(app);

        Company company = new Company();
        company.setApplication(savedApp);
        company.setManagerUser(savedManager);
        company.setName(body.companyName().trim());
        company.setRegionName(body.regionName().trim());
        company.setHeadquartersAddress(trimOrNull(body.headquartersAddress()));
        company.setDescription(trimOrNull(body.description()));
        company.setRegistrationNo(trimOrNull(body.registrationNo()));
        company.setContactEmail(body.contactEmail().trim().toLowerCase(Locale.ROOT));
        company.setContactPhone(trimOrNull(body.contactPhone()));
        company.setMaxOpsManagers(body.maxOpsManagers());
        company.setMaxTeamMembers(body.maxTeamMembers());
        company.setInviteCode(UUID.randomUUID().toString().replace("-", "").substring(0, 8).toUpperCase(Locale.ROOT));
        company.setActive(false);
        Company savedCompany = companyRepository.save(company);

        savedManager.setCompany(savedCompany);
        userRepository.save(savedManager);

        AuthController.AuthResponse auth = toAuthResponse(savedManager);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(new CompanyApplicationCreatedResponse(
                        auth.accessToken(),
                        auth.tokenType(),
                        auth.expiresInSeconds(),
                        auth.user(),
                        toResponse(savedApp)));
    }

    @GetMapping("/me")
    public ResponseEntity<?> getMyApplications(
            Authentication authentication,
            HttpServletRequest request) {
        User currentUser = resolveCurrentUser(authentication);
        if (currentUser == null) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.UNAUTHORIZED,
                    "UNAUTHORIZED",
                    "Authentication required or user not found",
                    null);
        }

        List<ApplicationResponse> apps = applicationRepository
                .findByApplicantUser_IdOrderBySubmittedAtDesc(currentUser.getId())
                .stream()
                .map(this::toResponse)
                .toList();

        return ResponseEntity.ok(apps);
    }

    @PostMapping("/me/withdraw")
    @Transactional
    public ResponseEntity<?> withdrawMyApplication(
            Authentication authentication,
            HttpServletRequest request) {
        User currentUser = resolveCurrentUser(authentication);
        if (currentUser == null) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.UNAUTHORIZED,
                    "UNAUTHORIZED",
                    "Authentication required or user not found",
                    null);
        }

        List<Application> apps = applicationRepository
                .findByApplicantUser_IdOrderBySubmittedAtDesc(currentUser.getId());
        if (apps.isEmpty()) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.NOT_FOUND,
                    "APPLICATION_NOT_FOUND",
                    "No application found for current user",
                    null);
        }

        Application latest = apps.get(0);
        if (!"PENDING".equalsIgnoreCase(latest.getStatus())) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.CONFLICT,
                    "INVALID_APPLICATION_STATE",
                    "Only PENDING applications can be withdrawn; current status: " + latest.getStatus(),
                    null);
        }

        latest.setStatus("WITHDRAWN");
        Application savedApp = applicationRepository.save(latest);

        currentUser.setAccountStatus("WITHDRAWN");
        userRepository.save(currentUser);

        return ResponseEntity.ok(toResponse(savedApp));
    }

    private User resolveCurrentUser(Authentication authentication) {
        if (authentication == null || authentication.getName() == null) {
            return null;
        }
        String principal = authentication.getName().trim();
        try {
            UUID userId = UUID.fromString(principal);
            return userRepository.findById(userId).orElse(null);
        } catch (IllegalArgumentException ex) {
            return userRepository.findByEmail(principal.toLowerCase(Locale.ROOT)).orElse(null);
        }
    }

    private AuthController.AuthResponse toAuthResponse(User user) {
        UUID companyId = user.getCompany() == null ? null : user.getCompany().getId();
        Long teamId = user.getTeam() == null ? null : user.getTeam().getId();
        String token = jwtService.generateToken(user.getId(), user.getEmail(), user.getRole());
        AuthController.UserProfile profile = new AuthController.UserProfile(
                user.getId(),
                user.getFullName(),
                user.getEmail(),
                user.getPhone(),
                user.getAuthProvider(),
                user.getRole(),
                user.getAccountStatus(),
                companyId,
                teamId,
                user.getApprovedAt());
        return new AuthController.AuthResponse(token, "Bearer", DEFAULT_EXPIRES_IN_SECONDS, profile);
    }

    private ApplicationResponse toResponse(Application app) {
        UUID reviewerId = app.getReviewedBy() == null ? null : app.getReviewedBy().getId();
        return new ApplicationResponse(
                app.getId(),
                app.getApplicantUser().getId(),
                app.getCompanyName(),
                app.getRegionName(),
                app.getHeadquartersAddress(),
                app.getDescription(),
                app.getRegistrationNo(),
                app.getContactEmail(),
                app.getContactPhone(),
                app.getMaxOpsManagers(),
                app.getMaxTeamMembers(),
                app.getStatus(),
                app.getRejectionReason(),
                reviewerId,
                app.getSubmittedAt(),
                app.getReviewedAt());
    }

    private static String trimOrNull(String value) {
        if (value == null) {
            return null;
        }
        String trimmed = value.trim();
        return trimmed.isEmpty() ? null : trimmed;
    }

    public record CompanyApplicationRequest(
            @NotBlank @Size(min = 2, max = 150) String fullName,
            @NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Size(min = 8, max = 128) String password,
            @Size(max = 30) String phone,
            @NotBlank @Size(max = 180) String companyName,
            @NotBlank @Size(max = 120) String regionName,
            @Size(max = 255) String headquartersAddress,
            String description,
            @Size(max = 100) String registrationNo,
            @NotBlank @Email @Size(max = 255) String contactEmail,
            @Size(max = 30) String contactPhone,
            @NotNull @Min(1) Integer maxOpsManagers,
            @NotNull @Min(1) Integer maxTeamMembers) {
    }

    public record ApplicationResponse(
            UUID id,
            UUID applicantUserId,
            String companyName,
            String regionName,
            String headquartersAddress,
            String description,
            String registrationNo,
            String contactEmail,
            String contactPhone,
            Integer maxOpsManagers,
            Integer maxTeamMembers,
            String status,
            String rejectionReason,
            UUID reviewedBy,
            Instant submittedAt,
            Instant reviewedAt) {
    }

    public record CompanyApplicationCreatedResponse(
            String accessToken,
            String tokenType,
            long expiresInSeconds,
            AuthController.UserProfile user,
            ApplicationResponse application) {
    }
}