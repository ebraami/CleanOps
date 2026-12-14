package com.cleanops;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.nullValue;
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

import com.cleanops.controller.AuthController;
import com.cleanops.controller.UserController;
import com.cleanops.model.Application;
import com.cleanops.model.Company;
import com.cleanops.model.User;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtAuthenticationFilter;
import com.cleanops.security.JwtService;
import com.jayway.jsonpath.JsonPath;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Nested;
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
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configuration.EnableWebSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(controllers = {AuthController.class, UserController.class})
@Import({AuthControllerTest.TestSecurityConfig.class, JwtService.class})
class AuthControllerTest {

    @TestConfiguration
    @EnableWebSecurity
    static class TestSecurityConfig {

        @Bean
        PasswordEncoder passwordEncoder() {
            return new BCryptPasswordEncoder();
        }

        @Bean
        SecurityFilterChain filterChain(HttpSecurity http, JwtService jwtService) throws Exception {
            http.csrf(AbstractHttpConfigurer::disable)
                    .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                    .authorizeHttpRequests(a -> a
                            .requestMatchers("/api/v1/auth/**", "/health").permitAll()
                            .anyRequest().authenticated())
                    .addFilterBefore(new JwtAuthenticationFilter(jwtService),
                            UsernamePasswordAuthenticationFilter.class);
            return http.build();
        }
    }

    private static final String PASSWORD = "Password123";

    @Autowired MockMvc mockMvc;
    @Autowired JwtService jwtService;
    @Autowired PasswordEncoder passwordEncoder;

    @MockBean UserRepository userRepository;
    @MockBean CompanyRepository companyRepository;
    @MockBean ApplicationRepository applicationRepository;

    @BeforeEach
    void resetMocks() {
        Mockito.reset(userRepository, companyRepository, applicationRepository);
        when(userRepository.findAll()).thenReturn(List.of());
    }

    private void stubSaveAssigningId() {
        when(userRepository.save(any(User.class))).thenAnswer(inv -> {
            User u = inv.getArgument(0);
            if (u.getId() == null) {
                ReflectionTestUtils.setField(u, "id", UUID.randomUUID());
            }
            return u;
        });
    }

    private Company approvedCompany(String code, int maxOps, int maxTeam) {
        Application app = new Application();
        app.setStatus("APPROVED");

        Company c = new Company();
        ReflectionTestUtils.setField(c, "id", UUID.randomUUID());
        c.setName("CleanOps Cairo");
        c.setRegionName("Cairo");
        c.setContactEmail("ops@cleanops.com");
        c.setInviteCode(code);
        c.setMaxOpsManagers(maxOps);
        c.setMaxTeamMembers(maxTeam);
        c.setActive(true);
        c.setApplication(app);
        return c;
    }

    private User storedUser(String email, String role, String status) {
        User u = new User();
        u.setFullName("Ana Ali");
        u.setEmail(email);
        u.setPasswordHash(passwordEncoder.encode(PASSWORD));
        u.setRole(role);
        u.setAccountStatus(status);
        ReflectionTestUtils.setField(u, "id", UUID.randomUUID());
        return u;
    }

    private String bearer(User user) {
        return "Bearer " + jwtService.generateToken(user.getId(), user.getEmail(), user.getRole());
    }

    @Nested
    @DisplayName("GET /api/v1/auth/invite-code/validate")
    class InviteCodeValidate {

        @Test
        void validCodeReturnsRemainingCapacities() throws Exception {
            Company company = approvedCompany("INVITE123", 2, 5);
            when(companyRepository.findByInviteCodeIgnoreCase("INVITE123")).thenReturn(Optional.of(company));

            mockMvc.perform(get("/api/v1/auth/invite-code/validate").param("code", "INVITE123"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.valid").value(true))
                    .andExpect(jsonPath("$.companyId").value(company.getId().toString()))
                    .andExpect(jsonPath("$.companyName").value("CleanOps Cairo"))
                    .andExpect(jsonPath("$.remainingOpsManagers").value(2))
                    .andExpect(jsonPath("$.remainingTeamMembers").value(5));
        }

        @Test
        void invalidCodeReturns404ProblemDetail() throws Exception {
            when(companyRepository.findByInviteCodeIgnoreCase("NOPE")).thenReturn(Optional.empty());
            when(companyRepository.findByInviteCode("NOPE")).thenReturn(Optional.empty());

            mockMvc.perform(get("/api/v1/auth/invite-code/validate").param("code", "NOPE"))
                    .andExpect(status().isNotFound())
                    .andExpect(jsonPath("$.status").value(404))
                    .andExpect(jsonPath("$.code").value("INVALID_INVITE_CODE"));
        }

        @Test
        void fullCapacityReturns409ProblemDetail() throws Exception {
            Company company = approvedCompany("FULLCODE", 0, 0);
            when(companyRepository.findByInviteCodeIgnoreCase("FULLCODE")).thenReturn(Optional.of(company));

            mockMvc.perform(get("/api/v1/auth/invite-code/validate").param("code", "FULLCODE"))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.status").value(409))
                    .andExpect(jsonPath("$.code").value("CAPACITY_EXCEEDED"));
        }
    }

    @Nested
    @DisplayName("POST /api/v1/auth/register/staff")
    class StaffRegister {

        private static final String BODY = """
                {"inviteCode":"INVITE123","targetRole":"TEAM_MEMBER",
                 "fullName":"Tamer Member","email":"tamer@clean.com","password":"Password123","phone":"01099999999"}""";

        @Test
        void validRequestCreatesPendingStaffAndApplicationWith201() throws Exception {
            Company company = approvedCompany("INVITE123", 2, 5);
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCodeIgnoreCase("INVITE123")).thenReturn(Optional.of(company));
            stubSaveAssigningId();

            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.accessToken").isNotEmpty())
                    .andExpect(jsonPath("$.user.role").value("TEAM_MEMBER"))
                    .andExpect(jsonPath("$.user.accountStatus").value("PENDING_APPROVAL"))
                    .andExpect(jsonPath("$.user.companyId").value(company.getId().toString()));

            ArgumentCaptor<User> userCaptor = ArgumentCaptor.forClass(User.class);
            verify(userRepository).save(userCaptor.capture());
            assertEquals("PENDING_APPROVAL", userCaptor.getValue().getAccountStatus());
            assertEquals("TEAM_MEMBER", userCaptor.getValue().getRole());
            verify(applicationRepository).save(any(Application.class));
        }

        @Test
        void duplicateEmailReturns409WithDuplicateEmailCode() throws Exception {
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(true);

            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.status").value(409))
                    .andExpect(jsonPath("$.code").value("DUPLICATE_EMAIL"));

            verify(userRepository, never()).save(any());
        }

        @Test
        void fullRoleCapacityReturns409WithCapacityExceededCode() throws Exception {
            Company company = approvedCompany("INVITE123", 1, 0);
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCodeIgnoreCase("INVITE123")).thenReturn(Optional.of(company));

            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.status").value(409))
                    .andExpect(jsonPath("$.code").value("CAPACITY_EXCEEDED"));

            verify(userRepository, never()).save(any());
        }

        @Test
        void invalidFieldsReturn400WithFieldErrors() throws Exception {
            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content("""
                            {"inviteCode":"12","targetRole":"","fullName":"A","email":"bad","password":"123"}"""))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.status").value(400))
                    .andExpect(jsonPath("$.fieldErrors").exists());
        }
    }

    @Nested
    @DisplayName("POST /api/v1/auth/login")
    class Login {

        @Test
        void activeUserGetsTokenWithEmailAndRole() throws Exception {
            User user = storedUser("ana@test.com", "CITIZEN", "ACTIVE");
            when(userRepository.findByEmail("ana@test.com")).thenReturn(Optional.of(user));

            String response = mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"Ana@Test.com","password":"Password123"}"""))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.user.id").value(user.getId().toString()))
                    .andExpect(jsonPath("$.user.role").value("CITIZEN"))
                    .andReturn().getResponse().getContentAsString();

            String token = JsonPath.read(response, "$.accessToken");
            Claims claims = jwtService.parse(token);
            assertEquals("ana@test.com", claims.getSubject());
            assertEquals("CITIZEN", claims.get("role", String.class));
            assertEquals(user.getId().toString(), claims.get("userId", String.class));
        }

        @Test
        void wrongPasswordReturns401ProblemDetail() throws Exception {
            when(userRepository.findByEmail("ana@test.com"))
                    .thenReturn(Optional.of(storedUser("ana@test.com", "CITIZEN", "ACTIVE")));

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"ana@test.com","password":"WrongPassword1"}"""))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.status").value(401))
                    .andExpect(jsonPath("$.code").value("INVALID_CREDENTIALS"));
        }

        @Test
        void pendingAccountReturns403ProblemDetail() throws Exception {
            when(userRepository.findByEmail("omar@clean.com"))
                    .thenReturn(Optional.of(storedUser("omar@clean.com", "COMPANY_MANAGER", "PENDING_APPROVAL")));

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"omar@clean.com","password":"Password123"}"""))
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.status").value(403))
                    .andExpect(jsonPath("$.code").value("ACCOUNT_NOT_ACTIVE"));
        }
    }

    @Nested
    @DisplayName("GET /api/v1/users/me")
    class Me {

        @Test
        void validTokenReturnsProfile() throws Exception {
            User user = storedUser("ana@test.com", "CITIZEN", "ACTIVE");
            when(userRepository.findByEmail("ana@test.com")).thenReturn(Optional.of(user));

            mockMvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(user)))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.id").value(user.getId().toString()))
                    .andExpect(jsonPath("$.name").value("Ana Ali"))
                    .andExpect(jsonPath("$.email").value("ana@test.com"))
                    .andExpect(jsonPath("$.role").value("CITIZEN"))
                    .andExpect(jsonPath("$.accountStatus").value("ACTIVE"))
                    .andExpect(jsonPath("$.companyId").value(nullValue()))
                    .andExpect(jsonPath("$.teamId").value(nullValue()))
                    .andExpect(jsonPath("$.passwordHash").doesNotExist());
        }

        @Test
        void noTokenReturns401() throws Exception {
            mockMvc.perform(get("/api/v1/users/me"))
                    .andExpect(status().isUnauthorized());
        }

        @Test
        void tokenSignedWithAnotherKeyReturns401() throws Exception {
            String forged = Jwts.builder().subject("ana@test.com").claim("role", "CITIZEN")
                    .signWith(Jwts.SIG.HS256.key().build()).compact();

            mockMvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + forged))
                    .andExpect(status().isUnauthorized());
        }
    }

    @Test
    @DisplayName("GET /health is public and returns { status: UP }")
    void healthIsPublic() throws Exception {
        mockMvc.perform(get("/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"));
    }
}