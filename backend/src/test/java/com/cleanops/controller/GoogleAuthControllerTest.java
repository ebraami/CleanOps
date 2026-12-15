package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.AuthProvider;
import com.cleanops.model.Role;
import com.cleanops.model.User;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.GoogleTokenVerifier;
import com.cleanops.security.GoogleTokenVerifier.GoogleUser;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.web.servlet.MockMvc;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.when;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
public class GoogleAuthControllerTest {

    private static final String VALID_TOKEN = "mock-google-id-token-1234567890";

    @Autowired private MockMvc mockMvc;
    @Autowired private UserRepository users;
    @Autowired private CompanyRepository companies;
    @Autowired private ApplicationRepository applications;
    @Autowired private PasswordEncoder passwordEncoder;

    @MockBean private GoogleTokenVerifier googleTokenVerifier;

    @BeforeEach
    void cleanDb() {
        List<User> existing = users.findAll();
        existing.forEach(u -> {
            u.setCompany(null);
            u.setTeam(null);
        });
        users.saveAll(existing);
        companies.deleteAll();
        applications.deleteAll();
        users.deleteAll();
    }

    @Test
    @DisplayName("GOOGLE-01: New citizen creates ACTIVE GOOGLE user and returns 201 with JWT")
    void newCitizenCreatedWith201() throws Exception {
        when(googleTokenVerifier.verify(VALID_TOKEN))
                .thenReturn(new GoogleUser("sub-new-1", "NewGoogle@Example.com", "Nour Google"));

        mockMvc.perform(post("/api/v1/auth/google").contentType(APPLICATION_JSON)
                        .content("{\"idToken\":\"" + VALID_TOKEN + "\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.accessToken").isNotEmpty())
                .andExpect(jsonPath("$.user.email").value("newgoogle@example.com"))
                .andExpect(jsonPath("$.user.role").value("CITIZEN"))
                .andExpect(jsonPath("$.user.authProvider").value("GOOGLE"))
                .andExpect(jsonPath("$.user.accountStatus").value("ACTIVE"));

        User saved = users.findByEmail("newgoogle@example.com").orElseThrow();
        assertEquals("sub-new-1", saved.getGoogleId());
    }

    @Test
    @DisplayName("GOOGLE-02: Existing active LOCAL citizen signs in with 200 and links googleId")
    void existingActiveCitizenReturns200() throws Exception {
        User citizen = new User();
        citizen.setFullName("Local Citizen");
        citizen.setEmail("local@example.com");
        citizen.setPasswordHash(passwordEncoder.encode("Password123!"));
        citizen.setAuthProvider(AuthProvider.LOCAL);
        citizen.setRole(Role.CITIZEN);
        citizen.setAccountStatus(AccountStatus.ACTIVE);
        users.save(citizen);

        when(googleTokenVerifier.verify(VALID_TOKEN))
                .thenReturn(new GoogleUser("sub-linked-1", "local@example.com", "Local Citizen"));

        mockMvc.perform(post("/api/v1/auth/google").contentType(APPLICATION_JSON)
                        .content("{\"idToken\":\"" + VALID_TOKEN + "\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accessToken").isNotEmpty())
                .andExpect(jsonPath("$.user.email").value("local@example.com"));

        assertEquals("sub-linked-1", users.findByEmail("local@example.com").orElseThrow().getGoogleId());
    }

    @Test
    @DisplayName("GOOGLE-03: Non-citizen or suspended user is rejected with 403 FORBIDDEN")
    void nonCitizenOrInactiveRejected() throws Exception {
        User staff = new User();
        staff.setFullName("Ops Manager");
        staff.setEmail("ops@example.com");
        staff.setPasswordHash(passwordEncoder.encode("Password123!"));
        staff.setAuthProvider(AuthProvider.LOCAL);
        staff.setRole(Role.OPERATIONS_MANAGER);
        staff.setAccountStatus(AccountStatus.ACTIVE);
        users.save(staff);

        when(googleTokenVerifier.verify(VALID_TOKEN))
                .thenReturn(new GoogleUser("sub-ops-1", "ops@example.com", "Ops Manager"));

        mockMvc.perform(post("/api/v1/auth/google").contentType(APPLICATION_JSON)
                        .content("{\"idToken\":\"" + VALID_TOKEN + "\"}"))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test
    @DisplayName("GOOGLE-04: Invalid Google token returns 401 INVALID_GOOGLE_TOKEN")
    void invalidGoogleTokenReturns401() throws Exception {
        when(googleTokenVerifier.verify(VALID_TOKEN))
                .thenThrow(new ApiException("INVALID_GOOGLE_TOKEN", HttpStatus.UNAUTHORIZED, "Invalid Google token"));

        mockMvc.perform(post("/api/v1/auth/google").contentType(APPLICATION_JSON)
                        .content("{\"idToken\":\"" + VALID_TOKEN + "\"}"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("INVALID_GOOGLE_TOKEN"));
    }

    @Test
    @DisplayName("GOOGLE-05: Short idToken fails bean validation with 400 VALIDATION_ERROR")
    void shortTokenReturns400() throws Exception {
        mockMvc.perform(post("/api/v1/auth/google").contentType(APPLICATION_JSON)
                        .content("{\"idToken\":\"short\"}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }
}
