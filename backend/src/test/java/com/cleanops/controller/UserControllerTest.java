package com.cleanops.controller;

import com.cleanops.model.Application;
import com.cleanops.model.Company;
import com.cleanops.model.User;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import jakarta.persistence.EntityManager;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.annotation.Transactional;

import static org.hamcrest.Matchers.nullValue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@Transactional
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
    private PasswordEncoder passwordEncoder;
    @Autowired
    private EntityManager entityManager;

    @BeforeEach
    void cleanDb() {
        entityManager.createQuery("DELETE FROM Company").executeUpdate();
        entityManager.createQuery("DELETE FROM Application").executeUpdate();
        entityManager.createQuery("DELETE FROM User").executeUpdate();
        entityManager.flush();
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
        user.setName("Flutter Citizen");
        user.setEmail("flutter1@cleanops.org");
        user.setPasswordHash(passwordEncoder.encode("Password123!"));
        user.setRole("CITIZEN");
        user.setAccountStatus("ACTIVE");
        user = userRepository.save(user);

        String token = jwtService.generateToken(user.getId(), user.getEmail(), user.getRole());

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(user.getId().toString()))
                .andExpect(jsonPath("$.name").value("Flutter Citizen"))
                .andExpect(jsonPath("$.email").value("flutter1@cleanops.org"))
                .andExpect(jsonPath("$.role").value("CITIZEN"))
                .andExpect(jsonPath("$.accountStatus").value("ACTIVE"))
                .andExpect(jsonPath("$.companyId").value(nullValue()))
                .andExpect(jsonPath("$.teamId").value(nullValue()));
    }

    @Test
    @DisplayName("ME-02: GET /api/v1/users/me includes companyId for operator user")
    public void testGetMeOperatorWithCompany() throws Exception {
        User manager = new User();
        manager.setName("Company Manager");
        manager.setEmail("manager@cleanops.org");
        manager.setPasswordHash(passwordEncoder.encode("Password123!"));
        manager.setRole("COMPANY_MANAGER");
        manager.setAccountStatus("ACTIVE");
        manager = userRepository.save(manager);

        Application application = new Application();
        application.setApplicantUser(manager);
        application.setCompanyName("EcoClean Co");
        application.setRegionName("Cairo");
        application.setContactEmail("contact@ecoclean.org");
        application.setMaxOpsManagers(2);
        application.setMaxTeamMembers(5);
        application.setStatus("APPROVED");
        entityManager.persist(application);

        Company company = new Company();
        company.setApplication(application);
        company.setManagerUser(manager);
        company.setName("EcoClean Co");
        company.setRegionName("Cairo");
        company.setContactEmail("contact@ecoclean.org");
        company.setInviteCode("ECO12345");
        company.setMaxOpsManagers(2);
        company.setMaxTeamMembers(5);
        company.setActive(true);
        company = companyRepository.save(company);

        User operator = new User();
        operator.setName("Ops Manager");
        operator.setEmail("ops@cleanops.org");
        operator.setPasswordHash(passwordEncoder.encode("Password123!"));
        operator.setRole("OPERATIONS_MANAGER");
        operator.setAccountStatus("ACTIVE");
        operator.setCompany(company);
        operator = userRepository.save(operator);

        String token = jwtService.generateToken(operator.getId(), operator.getEmail(), operator.getRole());

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.role").value("OPERATIONS_MANAGER"))
                .andExpect(jsonPath("$.companyId").value(company.getId().toString()))
                .andExpect(jsonPath("$.teamId").value(nullValue()));
    }

    @Test
    @DisplayName("ME-03: GET /api/v1/users/me returns 401 when user no longer exists")
    public void testGetMeUserNotFound() throws Exception {
        String token = jwtService.generateToken(UUID.randomUUID(), "unknown@cleanops.org", "CITIZEN");

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.error").value("Unauthorized"))
                .andExpect(jsonPath("$.message").value("User no longer exists"));
    }
}