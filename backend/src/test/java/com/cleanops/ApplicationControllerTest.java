package com.cleanops;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.cleanops.controller.ApplicationController;
import com.cleanops.model.Application;
import com.cleanops.model.Company;
import com.cleanops.model.User;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtAuthenticationFilter;
import com.cleanops.security.JwtService;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.mockito.Mockito;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(controllers = ApplicationController.class)
@Import({ApplicationControllerTest.TestConfig.class, JwtService.class})
class ApplicationControllerTest {

    @TestConfiguration
    static class TestConfig {

        @Bean
        PasswordEncoder passwordEncoder() {
            return new BCryptPasswordEncoder();
        }

        @Bean
        SecurityFilterChain testSecurityFilterChain(HttpSecurity http, JwtService jwtService)
                throws Exception {
            return http
                    .csrf(AbstractHttpConfigurer::disable)
                    .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                    .authorizeHttpRequests(a -> a
                            .requestMatchers(HttpMethod.POST, "/api/v1/applications/company").permitAll()
                            .anyRequest().authenticated())
                    .addFilterBefore(new JwtAuthenticationFilter(jwtService),
                            UsernamePasswordAuthenticationFilter.class)
                    .build();
        }
    }

    @Autowired MockMvc mockMvc;
    @Autowired JwtService jwtService;

    @MockBean ApplicationRepository applicationRepository;
    @MockBean CompanyRepository companyRepository;
    @MockBean UserRepository userRepository;

    @BeforeEach
    void resetMocks() {
        Mockito.reset(applicationRepository, companyRepository, userRepository);
    }

    private User pendingManager(UUID id, String email) {
        User u = new User();
        ReflectionTestUtils.setField(u, "id", id);
        u.setFullName("Mona Manager");
        u.setEmail(email);
        u.setPasswordHash("hashed");
        u.setAuthProvider("LOCAL");
        u.setRole("COMPANY_MANAGER");
        u.setAccountStatus("PENDING_APPROVAL");
        return u;
    }

    private String bearer(User user) {
        return "Bearer " + jwtService.generateToken(user.getId(), user.getEmail(), user.getRole());
    }

    @Test
    @DisplayName("POST /api/v1/applications/company creates pending manager, company, and application with 201")
    void submitCompanyApplicationSuccess() throws Exception {
        when(userRepository.existsByEmail("mona@cleanops.com")).thenReturn(false);
        when(userRepository.save(any(User.class))).thenAnswer(inv -> {
            User u = inv.getArgument(0);
            if (u.getId() == null) {
                ReflectionTestUtils.setField(u, "id", UUID.randomUUID());
            }
            return u;
        });
        when(applicationRepository.save(any(Application.class))).thenAnswer(inv -> {
            Application a = inv.getArgument(0);
            if (a.getId() == null) {
                ReflectionTestUtils.setField(a, "id", UUID.randomUUID());
            }
            if (a.getSubmittedAt() == null) {
                a.setSubmittedAt(Instant.now());
            }
            return a;
        });
        when(companyRepository.save(any(Company.class))).thenAnswer(inv -> {
            Company c = inv.getArgument(0);
            if (c.getId() == null) {
                ReflectionTestUtils.setField(c, "id", UUID.randomUUID());
            }
            return c;
        });

        String body = """
                {
                  "fullName": "Mona Manager",
                  "email": "mona@cleanops.com",
                  "password": "Password123",
                  "phone": "01011223344",
                  "companyName": "CleanOps Fayoum",
                  "regionName": "Fayoum",
                  "headquartersAddress": "Downtown Fayoum",
                  "description": "Waste collection operations",
                  "registrationNo": "REG-2026-01",
                  "contactEmail": "contact@cleanops.com",
                  "contactPhone": "01055667788",
                  "maxOpsManagers": 2,
                  "maxTeamMembers": 10
                }
                """;

        mockMvc.perform(post("/api/v1/applications/company")
                        .contentType(APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.accessToken").isNotEmpty())
                .andExpect(jsonPath("$.user.role").value("COMPANY_MANAGER"))
                .andExpect(jsonPath("$.user.accountStatus").value("PENDING_APPROVAL"))
                .andExpect(jsonPath("$.application.companyName").value("CleanOps Fayoum"))
                .andExpect(jsonPath("$.application.status").value("PENDING"));

        verify(applicationRepository).save(any(Application.class));
        verify(companyRepository).save(any(Company.class));
    }

    @Test
    @DisplayName("POST /api/v1/applications/company returns 409 DUPLICATE_EMAIL on existing email")
    void submitCompanyApplicationDuplicateEmail() throws Exception {
        when(userRepository.existsByEmail("mona@cleanops.com")).thenReturn(true);

        String body = """
                {
                  "fullName": "Mona Manager",
                  "email": "mona@cleanops.com",
                  "password": "Password123",
                  "companyName": "CleanOps Fayoum",
                  "regionName": "Fayoum",
                  "contactEmail": "contact@cleanops.com",
                  "maxOpsManagers": 2,
                  "maxTeamMembers": 10
                }
                """;

        mockMvc.perform(post("/api/v1/applications/company")
                        .contentType(APPLICATION_JSON)
                        .content(body))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.status").value(409))
                .andExpect(jsonPath("$.code").value("DUPLICATE_EMAIL"));

        verify(applicationRepository, never()).save(any());
    }

    @Test
    @DisplayName("GET /api/v1/applications/me returns current user applications")
    void getMyApplicationsSuccess() throws Exception {
        UUID userId = UUID.randomUUID();
        User user = pendingManager(userId, "mona@cleanops.com");

        Application app = new Application();
        ReflectionTestUtils.setField(app, "id", UUID.randomUUID());
        app.setApplicantUser(user);
        app.setCompanyName("CleanOps Fayoum");
        app.setRegionName("Fayoum");
        app.setContactEmail("contact@cleanops.com");
        app.setMaxOpsManagers(2);
        app.setMaxTeamMembers(10);
        app.setStatus("PENDING");
        app.setSubmittedAt(Instant.now());

        when(userRepository.findByEmail("mona@cleanops.com")).thenReturn(Optional.of(user));
        when(applicationRepository.findByApplicantUser_IdOrderBySubmittedAtDesc(userId))
                .thenReturn(List.of(app));

        mockMvc.perform(get("/api/v1/applications/me")
                        .header(HttpHeaders.AUTHORIZATION, bearer(user)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].companyName").value("CleanOps Fayoum"))
                .andExpect(jsonPath("$[0].status").value("PENDING"));
    }

    @Test
    @DisplayName("POST /api/v1/applications/me/withdraw transitions PENDING application to WITHDRAWN")
    void withdrawPendingApplicationSuccess() throws Exception {
        UUID userId = UUID.randomUUID();
        User user = pendingManager(userId, "mona@cleanops.com");

        Application app = new Application();
        ReflectionTestUtils.setField(app, "id", UUID.randomUUID());
        app.setApplicantUser(user);
        app.setCompanyName("CleanOps Fayoum");
        app.setRegionName("Fayoum");
        app.setContactEmail("contact@cleanops.com");
        app.setMaxOpsManagers(2);
        app.setMaxTeamMembers(10);
        app.setStatus("PENDING");

        when(userRepository.findByEmail("mona@cleanops.com")).thenReturn(Optional.of(user));
        when(applicationRepository.findByApplicantUser_IdOrderBySubmittedAtDesc(userId))
                .thenReturn(List.of(app));
        when(applicationRepository.save(any(Application.class))).thenAnswer(inv -> inv.getArgument(0));
        when(userRepository.save(any(User.class))).thenAnswer(inv -> inv.getArgument(0));

        mockMvc.perform(post("/api/v1/applications/me/withdraw")
                        .header(HttpHeaders.AUTHORIZATION, bearer(user)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("WITHDRAWN"));

        ArgumentCaptor<Application> appCaptor = ArgumentCaptor.forClass(Application.class);
        verify(applicationRepository).save(appCaptor.capture());
        assertEquals("WITHDRAWN", appCaptor.getValue().getStatus());
        assertEquals("WITHDRAWN", user.getAccountStatus());
    }

    @Test
    @DisplayName("POST /api/v1/applications/me/withdraw returns 409 when application is already APPROVED")
    void withdrawApprovedApplicationReturns409() throws Exception {
        UUID userId = UUID.randomUUID();
        User user = pendingManager(userId, "mona@cleanops.com");

        Application app = new Application();
        ReflectionTestUtils.setField(app, "id", UUID.randomUUID());
        app.setApplicantUser(user);
        app.setCompanyName("CleanOps Fayoum");
        app.setRegionName("Fayoum");
        app.setContactEmail("contact@cleanops.com");
        app.setMaxOpsManagers(2);
        app.setMaxTeamMembers(10);
        app.setStatus("APPROVED");

        when(userRepository.findByEmail("mona@cleanops.com")).thenReturn(Optional.of(user));
        when(applicationRepository.findByApplicantUser_IdOrderBySubmittedAtDesc(userId))
                .thenReturn(List.of(app));

        mockMvc.perform(post("/api/v1/applications/me/withdraw")
                        .header(HttpHeaders.AUTHORIZATION, bearer(user)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.status").value(409))
                .andExpect(jsonPath("$.code").value("INVALID_APPLICATION_STATE"));
    }
}