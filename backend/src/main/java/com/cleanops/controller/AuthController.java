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
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private static final Set<String> ALLOWED_STAFF_ROLES = Set.of("OPERATIONS_MANAGER", "TEAM_MEMBER");
    private static final Set<String> OCCUPIED_STATUSES = Set.of("ACTIVE", "PENDING_APPROVAL");
    private static final long DEFAULT_EXPIRES_IN_SECONDS = 3600L;

    private final UserRepository userRepository;
    private final CompanyRepository companyRepository;
    private final ApplicationRepository applicationRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public AuthController(
            UserRepository userRepository,
            CompanyRepository companyRepository,
            ApplicationRepository applicationRepository,
            PasswordEncoder passwordEncoder,
            JwtService jwtService) {
        this.userRepository = userRepository;
        this.companyRepository = companyRepository;
        this.applicationRepository = applicationRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    @GetMapping("/invite-code/validate")
    public ResponseEntity<?> validateInviteCode(
            @RequestParam(value = "code", required = false) String code,
            HttpServletRequest request) {
        Company company = findApprovedActiveCompany(code);
        if (company == null) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.NOT_FOUND,
                    "INVALID_INVITE_CODE",
                    "Invite code is invalid, missing, or not associated with an approved company",
                    null);
        }

        int remainingOps = remainingCapacityForRole(company, "OPERATIONS_MANAGER");
        int remainingTeam = remainingCapacityForRole(company, "TEAM_MEMBER");

        if (remainingOps <= 0 && remainingTeam <= 0) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.CONFLICT,
                    "CAPACITY_EXCEEDED",
                    "Company has no remaining capacity for operations managers or team members",
                    null);
        }

        return ResponseEntity.ok(new InviteCodeValidationResponse(
                true,
                company.getId(),
                company.getName(),
                Math.max(0, remainingOps),
                Math.max(0, remainingTeam)));
    }

    @PostMapping("/register/staff")
    @Transactional
    public ResponseEntity<?> registerStaff(
            @Valid @RequestBody StaffRegisterRequest body,
            HttpServletRequest request) {
        String targetRole = body.targetRole().trim().toUpperCase(Locale.ROOT);
        if (!ALLOWED_STAFF_ROLES.contains(targetRole)) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.BAD_REQUEST,
                    "VALIDATION_ERROR",
                    "targetRole must be OPERATIONS_MANAGER or TEAM_MEMBER",
                    null);
        }

        String email = normalizeEmail(body.email());
        if (userRepository.existsByEmail(email)) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.CONFLICT,
                    "DUPLICATE_EMAIL",
                    "An account with this email already exists",
                    null);
        }

        Company company = findApprovedActiveCompany(body.inviteCode());
        if (company == null) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.NOT_FOUND,
                    "INVALID_INVITE_CODE",
                    "Invite code is invalid or not associated with an approved company",
                    null);
        }

        int remaining = remainingCapacityForRole(company, targetRole);
        if (remaining <= 0) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.CONFLICT,
                    "CAPACITY_EXCEEDED",
                    "No remaining capacity for role " + targetRole + " in company " + company.getName(),
                    null);
        }

        User user = new User();
        user.setFullName(body.fullName().trim());
        user.setEmail(email);
        user.setPasswordHash(passwordEncoder.encode(body.password()));
        user.setAuthProvider("LOCAL");
        user.setRole(targetRole);
        user.setAccountStatus("PENDING_APPROVAL");
        user.setCompany(company);
        if (body.phone() != null && !body.phone().isBlank()) {
            user.setPhone(body.phone().trim());
        }
        User savedUser = userRepository.save(user);

        Application app = new Application();
        app.setApplicantUser(savedUser);
        app.setCompanyName(company.getName());
        app.setRegionName(company.getRegionName());
        app.setHeadquartersAddress(company.getHeadquartersAddress());
        app.setDescription(company.getDescription());
        app.setRegistrationNo(company.getRegistrationNo());
        app.setContactEmail(company.getContactEmail());
        app.setContactPhone(company.getContactPhone());
        app.setMaxOpsManagers(company.getMaxOpsManagers());
        app.setMaxTeamMembers(company.getMaxTeamMembers());
        app.setStatus("PENDING");
        applicationRepository.save(app);

        return ResponseEntity.status(HttpStatus.CREATED).body(toAuthResponse(savedUser));
    }

    @PostMapping("/login")
    public ResponseEntity<?> login(
            @Valid @RequestBody LoginRequest body,
            HttpServletRequest request) {
        User user = userRepository.findByEmail(normalizeEmail(body.email())).orElse(null);
        if (user == null || user.getPasswordHash() == null
                || !passwordEncoder.matches(body.password(), user.getPasswordHash())) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.UNAUTHORIZED,
                    "INVALID_CREDENTIALS",
                    "Invalid email or password",
                    null);
        }
        if (!"ACTIVE".equals(user.getAccountStatus())) {
            return GlobalExceptionHandler.problem(
                    request,
                    HttpStatus.FORBIDDEN,
                    "ACCOUNT_NOT_ACTIVE",
                    "Account status: " + user.getAccountStatus(),
                    null);
        }
        return ResponseEntity.ok(toAuthResponse(user));
    }

    private Company findApprovedActiveCompany(String rawCode) {
        if (rawCode == null || rawCode.isBlank()) {
            return null;
        }
        String code = rawCode.trim();
        Company company = companyRepository.findByInviteCodeIgnoreCase(code)
                .orElseGet(() -> companyRepository.findByInviteCode(code).orElse(null));
        if (company == null || !Boolean.TRUE.equals(company.getActive())) {
            return null;
        }
        Application sourceApp = company.getApplication();
        if (sourceApp != null && !"APPROVED".equalsIgnoreCase(sourceApp.getStatus())) {
            return null;
        }
        return company;
    }

    private int remainingCapacityForRole(Company company, String role) {
        int maxAllowed = "OPERATIONS_MANAGER".equals(role)
                ? (company.getMaxOpsManagers() == null ? 0 : company.getMaxOpsManagers())
                : (company.getMaxTeamMembers() == null ? 0 : company.getMaxTeamMembers());

        List<User> companyUsers = userRepository.findAll().stream()
                .filter(u -> u.getCompany() != null && company.getId().equals(u.getCompany().getId()))
                .filter(u -> role.equalsIgnoreCase(u.getRole()))
                .filter(u -> u.getAccountStatus() != null
                        && OCCUPIED_STATUSES.contains(u.getAccountStatus().toUpperCase(Locale.ROOT)))
                .toList();

        return maxAllowed - companyUsers.size();
    }

    private AuthResponse toAuthResponse(User user) {
        UUID companyId = user.getCompany() == null ? null : user.getCompany().getId();
        Long teamId = user.getTeam() == null ? null : user.getTeam().getId();
        String token = jwtService.generateToken(user.getId(), user.getEmail(), user.getRole());
        UserProfile profile = new UserProfile(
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
        return new AuthResponse(token, "Bearer", DEFAULT_EXPIRES_IN_SECONDS, profile);
    }

    private static String normalizeEmail(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    public record InviteCodeValidationResponse(
            boolean valid,
            UUID companyId,
            String companyName,
            int remainingOpsManagers,
            int remainingTeamMembers) {
    }

    public record StaffRegisterRequest(
            @NotBlank @Size(min = 4, max = 32) String inviteCode,
            @NotBlank String targetRole,
            @NotBlank @Size(min = 2, max = 150) String fullName,
            @NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Size(min = 8, max = 128) String password,
            @Size(max = 30) String phone) {
    }

    public record LoginRequest(
            @NotBlank @Email String email,
            @NotBlank @Size(min = 8, max = 128) String password) {
    }

    public record UserProfile(
            UUID id,
            String fullName,
            String email,
            String phone,
            String authProvider,
            String role,
            String accountStatus,
            UUID companyId,
            Long teamId,
            Instant approvedAt) {
    }

    public record AuthResponse(
            String accessToken,
            String tokenType,
            long expiresInSeconds,
            UserProfile user) {
    }
}