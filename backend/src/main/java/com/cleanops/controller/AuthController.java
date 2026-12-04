package com.cleanops.controller;

import com.cleanops.model.Company;
import com.cleanops.model.User;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.util.Locale;
import java.util.UUID;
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

    private final UserRepository userRepository;
    private final CompanyRepository companyRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    public AuthController(UserRepository userRepository, CompanyRepository companyRepository,
                          PasswordEncoder passwordEncoder, JwtService jwtService) {
        this.userRepository = userRepository;
        this.companyRepository = companyRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
    }

    // 1) Citizen signup: ACTIVE immediately
    @PostMapping("/signup")
    public ResponseEntity<?> signup(@Valid @RequestBody CitizenRequest body) {
        String email = normalize(body.email());
        if (userRepository.existsByEmail(email)) {
            return error(HttpStatus.CONFLICT, "Email is already registered");
        }
        User user = newUser(body.name(), email, body.password(), "CITIZEN", "ACTIVE");
        userRepository.save(user);
        return ResponseEntity.status(HttpStatus.CREATED).body(authResponse(user));
    }

    // 2) Operator signup: company PENDING, user PENDING_APPROVAL
    @PostMapping("/signup/operator")
    @Transactional
    public ResponseEntity<?> signupOperator(@Valid @RequestBody OperatorRequest body) {
        String email = normalize(body.email());
        if (userRepository.existsByEmail(email)) {
            return error(HttpStatus.CONFLICT, "Email is already registered");
        }
        Company company = new Company();
        company.setName(body.companyName().trim());
        company.setServiceArea(body.serviceArea().trim());
        // invite_code is required in the database
        company.setInviteCode(UUID.randomUUID().toString().substring(0, 8).toUpperCase(Locale.ROOT));
        company.setStatus("PENDING");
        companyRepository.save(company);

        User user = newUser(body.name(), email, body.password(), "OPERATOR", "PENDING_APPROVAL");
        user.setPhone(body.phone().trim());
        user.setCompany(company);
        userRepository.save(user);
        return pending();
    }

    // 3) Team member signup: linked to a company by its code
    @PostMapping("/signup/team-member")
    public ResponseEntity<?> signupTeamMember(@Valid @RequestBody TeamMemberRequest body) {
        String email = normalize(body.email());
        if (userRepository.existsByEmail(email)) {
            return error(HttpStatus.CONFLICT, "Email is already registered");
        }
        Company company = companyRepository.findByInviteCode(body.companyCode().trim()).orElse(null);
        if (company == null || !"APPROVED".equals(company.getStatus())) {
            return error(HttpStatus.BAD_REQUEST, "Invalid company code");
        }
        User user = newUser(body.name(), email, body.password(), "TEAM_MEMBER", "PENDING_APPROVAL");
        user.setPhone(body.phone().trim());
        user.setCompany(company);
        userRepository.save(user);
        return pending();
    }

    // 4) Login: password check, then status check
    @PostMapping("/login")
    public ResponseEntity<?> login(@Valid @RequestBody LoginRequest body) {
        User user = userRepository.findByEmail(normalize(body.email())).orElse(null);
        if (user == null || !passwordEncoder.matches(body.password(), user.getPasswordHash())) {
            return error(HttpStatus.UNAUTHORIZED, "Invalid email or password");
        }
        if (!"ACTIVE".equals(user.getAccountStatus())) {
            return error(HttpStatus.FORBIDDEN, "Account status: " + user.getAccountStatus());
        }
        return ResponseEntity.ok(authResponse(user));
    }

    private User newUser(String name, String email, String password, String role, String status) {
        User user = new User();
        user.setName(name.trim());
        user.setEmail(email);
        user.setPasswordHash(passwordEncoder.encode(password)); // BCrypt
        user.setRole(role);
        user.setAccountStatus(status);
        return user;
    }

    private AuthResponse authResponse(User user) {
        Long teamId = user.getTeam() == null ? null : user.getTeam().getId();
        String token = jwtService.generateToken(user.getId(), user.getEmail(), user.getRole());
        return new AuthResponse(token,
                new AuthUser(user.getId(), user.getName(), user.getRole(), teamId));
    }

    private static String normalize(String email) {
        return email.trim().toLowerCase(Locale.ROOT);
    }

    private static ResponseEntity<?> pending() {
        return ResponseEntity.status(HttpStatus.ACCEPTED).body(
                new PendingResponse("PENDING_APPROVAL", "Your request is awaiting approval"));
    }

    private static ResponseEntity<?> error(HttpStatus status, String message) {
        return ResponseEntity.status(status).body(
                new UserController.ApiError(status.value(), status.getReasonPhrase(), message));
    }

    public record CitizenRequest(
            @NotBlank @Size(max = 255) String name,
            @NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Size(min = 8, max = 72) String password) {
    }

    public record OperatorRequest(
            @NotBlank @Size(max = 255) String name,
            @NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Size(min = 8, max = 72) String password,
            @NotBlank @Size(max = 30) String phone,
            @NotBlank @Size(max = 180) String companyName,
            @NotBlank @Size(max = 150) String serviceArea) {
    }

    public record TeamMemberRequest(
            @NotBlank @Size(max = 255) String name,
            @NotBlank @Email @Size(max = 255) String email,
            @NotBlank @Size(min = 8, max = 72) String password,
            @NotBlank @Size(max = 30) String phone,
            @NotBlank @Size(max = 32) String companyCode) {
    }

    public record LoginRequest(@NotBlank String email, @NotBlank String password) {
    }

    public record AuthUser(UUID id, String name, String role, Long teamId) {
    }

    public record AuthResponse(String accessToken, AuthUser user) {
    }

    public record PendingResponse(String status, String message) {
    }
}