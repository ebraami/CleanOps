
package com.cleanops.controller;

import com.cleanops.dto.AuthResponse;
import com.cleanops.exception.ApiException;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.AuthProvider;
import com.cleanops.model.ApplicationStatus;
import com.cleanops.model.Company;
import com.cleanops.model.CompanyApplication;
import com.cleanops.model.Role;
import com.cleanops.model.User;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import com.cleanops.security.LoginAttemptService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.Locale;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final UserRepository users;
    private final CompanyRepository companies;
    private final ApplicationRepository applications;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final LoginAttemptService attempts;

    public AuthController(UserRepository users, CompanyRepository companies,
                          ApplicationRepository applications,
                          PasswordEncoder passwordEncoder, JwtService jwtService,
                          LoginAttemptService attempts) {
        this.users = users;
        this.companies = companies;
        this.applications = applications;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.attempts = attempts;
    }

    @PostMapping("/register/citizen")
    public ResponseEntity<AuthResponse> registerCitizen(
            @Valid @RequestBody CitizenRegisterRequest body) {

        String email = normalize(body.email());
        ensureEmailAvailable(email);

        User user = new User();
        user.setFullName(body.fullName().trim());
        user.setEmail(email);
        user.setPasswordHash(passwordEncoder.encode(body.password()));
        user.setPhone(body.phone() == null || body.phone().isBlank()
                ? null : body.phone().trim());
        user.setAuthProvider(AuthProvider.LOCAL);
        user.setRole(Role.CITIZEN);
        user.setAccountStatus(AccountStatus.ACTIVE);

        User saved = users.save(user);

        return ResponseEntity.status(HttpStatus.CREATED)
                .body(jwtService.createAuthResponse(saved));
    }

    @PostMapping("/register/staff")
    @Transactional
    public ResponseEntity<AuthResponse> registerStaff(
            @Valid @RequestBody StaffRegisterRequest body) {

        String email = normalize(body.email());
        ensureEmailAvailable(email);

        Company company = companies.findByInviteCodeForUpdate(
                        body.inviteCode().trim().toUpperCase(Locale.ROOT))
                .filter(c -> Boolean.TRUE.equals(c.getActive()))
                .filter(c -> c.getApplication() != null
                        && c.getApplication().getStatus() == ApplicationStatus.APPROVED)
                .orElseThrow(() -> new ApiException(
                        "INVALID_INVITE_CODE", HttpStatus.NOT_FOUND,
                        "Invite code is invalid or the company is not approved"));

        if (body.targetRole() != Role.OPERATIONS_MANAGER
                && body.targetRole() != Role.TEAM_MEMBER) {
            throw new ApiException(
                    "VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                    "Staff role must be OPERATIONS_MANAGER or TEAM_MEMBER");
        }

        int roleCapacity = body.targetRole() == Role.OPERATIONS_MANAGER
                ? company.getMaxOpsManagers()
                : company.getMaxTeamMembers();

        long currentCount = users.countByCompany_IdAndRoleAndAccountStatusIn(
                company.getId(),
                body.targetRole(),
                List.of(AccountStatus.ACTIVE, AccountStatus.PENDING_APPROVAL));

        if (currentCount >= roleCapacity) {
            throw new ApiException(
                    "CAPACITY_EXCEEDED", HttpStatus.CONFLICT,
                    "No remaining capacity for the selected staff role");
        }

        User user = new User();
        user.setFullName(body.fullName().trim());
        user.setEmail(email);
        user.setPasswordHash(passwordEncoder.encode(body.password()));
        user.setPhone(body.phone() == null || body.phone().isBlank()
                ? null : body.phone().trim());
        user.setAuthProvider(AuthProvider.LOCAL);
        user.setRole(body.targetRole());
        user.setAccountStatus(AccountStatus.PENDING_APPROVAL);
        user.setCompany(company);

        User saved = users.save(user);

        return ResponseEntity.status(HttpStatus.CREATED)
                .body(jwtService.createAuthResponse(saved));
    }

    @PostMapping("/login")
    public ResponseEntity<AuthResponse> login(
            @Valid @RequestBody LoginRequest body) {

        String email = normalize(body.email());

        if (attempts.isBlocked(email)) {
            throw new ApiException(
                    "RATE_LIMIT_EXCEEDED", HttpStatus.TOO_MANY_REQUESTS,
                    "Too many failed attempts, try again later");
        }

        User user = users.findByEmail(email).orElse(null);

        if (user == null || user.getPasswordHash() == null
                || !passwordEncoder.matches(
                body.password(), user.getPasswordHash())) {

            attempts.recordFailure(email);

            throw new ApiException(
                    "INVALID_CREDENTIALS", HttpStatus.UNAUTHORIZED,
                    "Invalid email or password");
        }

        attempts.reset(email);

        AccountStatus status = user.getAccountStatus();

        if (status != AccountStatus.ACTIVE
                && status != AccountStatus.PENDING_APPROVAL) {
            if (status == AccountStatus.REJECTED && user.getRole() == Role.COMPANY_MANAGER) {
                CompanyApplication application = applications
                        .findFirstByApplicantUser_IdOrderBySubmittedAtDesc(user.getId())
                        .orElse(null);
                if (application != null && application.getStatus() == ApplicationStatus.WITHDRAWN) {
                    throw new ApiException(
                            "APPLICATION_WITHDRAWN", HttpStatus.FORBIDDEN,
                            "Your company application was withdrawn.");
                }
                if (application != null && application.getStatus() == ApplicationStatus.REJECTED) {
                    throw new ApiException(
                            "FORBIDDEN", HttpStatus.FORBIDDEN,
                            "Your company application was rejected.");
                }
            }
            throw new ApiException(
                    "FORBIDDEN", HttpStatus.FORBIDDEN,
                    "Account is " + status);
        }

        return ResponseEntity.ok(jwtService.createAuthResponse(user));
    }

    private void ensureEmailAvailable(String email) {
        if (users.existsByEmail(email)) {
            throw new ApiException(
                    "DUPLICATE_EMAIL", HttpStatus.CONFLICT,
                    "Email is already registered");
        }
    }

    private static String normalize(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    public record CitizenRegisterRequest(
            @NotBlank @Size(min = 2, max = 150) String fullName,
            @NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Size(min = 8, max = 128) String password,
            @Size(max = 30) String phone) {
    }

    public record StaffRegisterRequest(
            @NotBlank @Size(min = 4, max = 32) String inviteCode,
            @NotNull Role targetRole,
            @NotBlank @Size(min = 2, max = 150) String fullName,
            @NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Size(min = 8, max = 128) String password,
            @Size(max = 30) String phone) {
    }

    public record LoginRequest(
            @NotBlank @Email String email,
            @NotBlank @Size(min = 8, max = 128) String password) {
    }
}
