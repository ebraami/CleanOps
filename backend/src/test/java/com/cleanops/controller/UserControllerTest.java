package com.cleanops.controller;

import com.cleanops.model.AccountStatus;
import com.cleanops.model.ApplicationStatus;
import com.cleanops.model.AuthProvider;
import com.cleanops.model.Company;
import com.cleanops.model.CompanyApplication;
import com.cleanops.model.Role;
import com.cleanops.model.User;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;

import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
public class UserControllerTest {

    @Autowired
    private MockMvc mockMvc;
    @Autowired
    private JwtService jwtService;
    @Autowired
    private UserRepository userRepository;
    @Autowired
    private CompanyRepository companyRepository;
    @Autowired
    private ApplicationRepository applicationRepository;
    @Autowired
    private PasswordEncoder passwordEncoder;

    @BeforeEach
    void cleanDb() {
        List<User> existing = userRepository.findAll();
        existing.forEach(u -> {
            u.setCompany(null);
            u.setTeam(null);
        });
        userRepository.saveAll(existing);
        companyRepository.deleteAll();
        applicationRepository.deleteAll();
        userRepository.deleteAll();
    }

    @Test
    @DisplayName("HEALTH-01: GET /health is public and returns UP")
    public void testHealthEndpoint() throws Exception {
        mockMvc.perform(get("/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"));
    }

    @Test
    @DisplayName("ME-01: GET /api/v1/users/me returns 200 with full profile shape for active citizen")
    public void testGetMeCitizenSuccess() throws Exception {
        User user = new User();
        user.setFullName("Flutter Citizen");
        user.setEmail("flutter1@cleanops.org");
        user.setPasswordHash(passwordEncoder.encode("Password123!"));
        user.setAuthProvider(AuthProvider.LOCAL);
        user.setRole(Role.CITIZEN);
        user.setAccountStatus(AccountStatus.ACTIVE);
        user = userRepository.save(user);

        String token = jwtService.generateToken(user);

        mockMvc.perform(get("/api/v1/users/me")
                .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(user.getId().toString()))
                .andExpect(jsonPath("$.fullName").value("Flutter Citizen"))
                .andExpect(jsonPath("$.email").value("flutter1@cleanops.org"))
                .andExpect(jsonPath("$.authProvider").value("LOCAL"))
                .andExpect(jsonPath("$.role").value("CITIZEN"))
                .andExpect(jsonPath("$.accountStatus").value("ACTIVE"))
                .andExpect(jsonPath("$.companyId").value(nullValue()))
                .andExpect(jsonPath("$.teamId").value(nullValue()));
    }

    @Test
    @DisplayName("ME-02: GET /api/v1/users/me includes companyId for operations manager user")
    public void testGetMeOperationsManagerWithCompany() throws Exception {
        User manager = new User();
        manager.setFullName("Tarek Mansour");
        manager.setEmail("manager@cleanops.org");
        manager.setPasswordHash(passwordEncoder.encode("Password123!"));
        manager.setAuthProvider(AuthProvider.LOCAL);
        manager.setRole(Role.COMPANY_MANAGER);
        manager.setAccountStatus(AccountStatus.ACTIVE);
        manager = userRepository.save(manager);

        CompanyApplication app = new CompanyApplication();
        app.setApplicantUser(manager);
        app.setCompanyName("EcoClean Co");
        app.setRegionName("Cairo Governorate");
        app.setContactEmail("contact@ecoclean.org");
        app.setMaxOpsManagers(5);
        app.setMaxTeamMembers(20);
        app.setStatus(ApplicationStatus.APPROVED);
        app.setReviewedAt(Instant.now());
        app = applicationRepository.save(app);

        Company company = new Company();
        company.setApplication(app);
        company.setManager(manager);
        company.setName("EcoClean Co");
        company.setRegionName("Cairo Governorate");
        company.setContactEmail("contact@ecoclean.org");
        company.setInviteCode("ECO12345");
        company.setMaxOpsManagers(5);
        company.setMaxTeamMembers(20);
        company.setActive(true);
        company = companyRepository.save(company);

        User ops = new User();
        ops.setFullName("Ops Manager");
        ops.setEmail("ops@cleanops.org");
        ops.setPasswordHash(passwordEncoder.encode("Password123!"));
        ops.setAuthProvider(AuthProvider.LOCAL);
        ops.setRole(Role.OPERATIONS_MANAGER);
        ops.setAccountStatus(AccountStatus.ACTIVE);
        ops.setCompany(company);
        ops = userRepository.save(ops);

        String token = jwtService.generateToken(ops);

        mockMvc.perform(get("/api/v1/users/me")
                .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.role").value("OPERATIONS_MANAGER"))
                .andExpect(jsonPath("$.companyId").value(company.getId().toString()))
                .andExpect(jsonPath("$.teamId").value(nullValue()));
    }

    @Test
    @DisplayName("ME-03: GET /api/v1/users/me returns 404 ProblemDetail when user no longer exists")
    public void testGetMeUserNotFound() throws Exception {
        String token = jwtService.generateToken(
                UUID.randomUUID(), Role.CITIZEN.name(), AccountStatus.ACTIVE.name(), null, null);

        mockMvc.perform(get("/api/v1/users/me")
                .header("Authorization", "Bearer " + token))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.status").value(404))
                .andExpect(jsonPath("$.code").value("NOT_FOUND"))
                .andExpect(jsonPath("$.detail").value("User no longer exists"));
    }
}
