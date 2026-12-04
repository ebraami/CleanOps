package com.cleanops;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.nullValue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertSame;

import com.cleanops.controller.AuthController;
import com.cleanops.controller.UserController;
import com.cleanops.model.Company;
import com.cleanops.model.User;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtAuthenticationFilter;
import com.cleanops.security.JwtService;
import com.jayway.jsonpath.JsonPath;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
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

/**
 * MockMvc tests for Auth + validation + /users/me + /health.
 * No database and no Firebase: repositories are mocked, JWTs are real (signed by the real JwtService).
 */
@WebMvcTest(controllers = {AuthController.class, UserController.class})
@Import({AuthControllerTest.TestSecurityConfig.class, JwtService.class})
class AuthControllerTest {

    /** Same rules as production: stateless, /api/v1/auth/** and /health public, everything else needs a JWT. */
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

    @org.junit.jupiter.api.BeforeEach
    void resetMocks() {
        org.mockito.Mockito.reset(userRepository, companyRepository);
    }

    // ---------- helpers ----------

    /** A real repository gives the saved user an id; the mock must do the same or the token cannot be built. */
    private void stubSaveAssigningId() {
        when(userRepository.save(any(User.class))).thenAnswer(inv -> {
            User u = inv.getArgument(0);
            ReflectionTestUtils.setField(u, "id", UUID.randomUUID());
            return u;
        });
    }

    private User storedUser(String email, String role, String status) {
        User u = new User();
        u.setName("Ana Ali");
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

    // ---------- citizen signup ----------

    @Nested
    @DisplayName("POST /api/v1/auth/signup")
    class CitizenSignup {

        @Test
        void createsActiveCitizenAndReturnsToken() throws Exception {
            when(userRepository.existsByEmail("ana@test.com")).thenReturn(false);
            stubSaveAssigningId();

            mockMvc.perform(post("/api/v1/auth/signup").contentType(APPLICATION_JSON).content("""
                            {"name":"Ana Ali","email":"Ana@Test.com","password":"Password123"}"""))
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.accessToken").isNotEmpty())
                    .andExpect(jsonPath("$.user.id").isNotEmpty())
                    .andExpect(jsonPath("$.user.name").value("Ana Ali"))
                    .andExpect(jsonPath("$.user.role").value("CITIZEN"));

            ArgumentCaptor<User> saved = ArgumentCaptor.forClass(User.class);
            verify(userRepository).save(saved.capture());
            assertEquals("ana@test.com", saved.getValue().getEmail());      // lower-cased
            assertEquals("ACTIVE", saved.getValue().getAccountStatus());
            assertEquals(false, PASSWORD.equals(saved.getValue().getPasswordHash())); // never stored as plain text
        }

        @Test
        void duplicateEmailReturns409() throws Exception {
            when(userRepository.existsByEmail("ana@test.com")).thenReturn(true);

            mockMvc.perform(post("/api/v1/auth/signup").contentType(APPLICATION_JSON).content("""
                            {"name":"Ana Ali","email":"ana@test.com","password":"Password123"}"""))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.status").value(409))
                    .andExpect(jsonPath("$.error").value("Conflict"))
                    .andExpect(jsonPath("$.message").value("Email is already registered"));

            verify(userRepository, never()).save(any());
        }

        @Test
        void invalidFieldsReturn400WithFieldNames() throws Exception {
            mockMvc.perform(post("/api/v1/auth/signup").contentType(APPLICATION_JSON).content("""
                            {"name":"","email":"not-an-email","password":"123"}"""))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.status").value(400))
                    .andExpect(jsonPath("$.error").value("Bad Request"))
                    .andExpect(jsonPath("$.message", containsString("name")))
                    .andExpect(jsonPath("$.message", containsString("email")))
                    .andExpect(jsonPath("$.message", containsString("password")));

            verify(userRepository, never()).save(any());
        }

        @Test
        void passwordLongerThan72CharsReturns400() throws Exception {
            String body = "{\"name\":\"Ana\",\"email\":\"ana@test.com\",\"password\":\"" + "a".repeat(73) + "\"}";

            mockMvc.perform(post("/api/v1/auth/signup").contentType(APPLICATION_JSON).content(body))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.message", containsString("password")));
        }

        @Test
        void missingFieldsReturn400() throws Exception {
            mockMvc.perform(post("/api/v1/auth/signup").contentType(APPLICATION_JSON).content("{}"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.message", containsString("email")));
        }

        @Test
        void malformedJsonReturns400() throws Exception {
            mockMvc.perform(post("/api/v1/auth/signup").contentType(APPLICATION_JSON).content("{ not json"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.status").value(400))
                    .andExpect(jsonPath("$.message").value("Malformed or missing JSON request body"));
        }

        @Test
        void missingBodyReturns400() throws Exception {
            mockMvc.perform(post("/api/v1/auth/signup").contentType(APPLICATION_JSON))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.status").value(400));
        }

        @Test
        void wrongHttpMethodReturns405InJsonShape() throws Exception {
            mockMvc.perform(get("/api/v1/auth/login"))
                    .andExpect(status().isMethodNotAllowed())
                    .andExpect(jsonPath("$.status").value(405))
                    .andExpect(jsonPath("$.error").value("Method Not Allowed"));
        }
    }

    // ---------- operator signup ----------

    @Nested
    @DisplayName("POST /api/v1/auth/signup/operator")
    class OperatorSignup {

        private static final String BODY = """
                {"name":"Omar Operator","email":"omar@clean.com","password":"Password123",
                 "phone":" 01012345678 ","companyName":" Clean Co ","serviceArea":" Fayoum "}""";

        @Test
        void createsPendingCompanyAndPendingUser() throws Exception {
            when(userRepository.existsByEmail("omar@clean.com")).thenReturn(false);

            mockMvc.perform(post("/api/v1/auth/signup/operator").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isAccepted())
                    .andExpect(jsonPath("$.status").value("PENDING_APPROVAL"));

            ArgumentCaptor<Company> company = ArgumentCaptor.forClass(Company.class);
            verify(companyRepository).save(company.capture());
            assertEquals("PENDING", company.getValue().getStatus());
            assertEquals("Clean Co", company.getValue().getName()); // trimmed

            ArgumentCaptor<User> user = ArgumentCaptor.forClass(User.class);
            verify(userRepository).save(user.capture());
            assertEquals("OPERATOR", user.getValue().getRole());
            assertEquals("PENDING_APPROVAL", user.getValue().getAccountStatus());
            assertSame(company.getValue(), user.getValue().getCompany());
        }

        @Test
        void duplicateEmailReturns409AndCreatesNothing() throws Exception {
            when(userRepository.existsByEmail("omar@clean.com")).thenReturn(true);

            mockMvc.perform(post("/api/v1/auth/signup/operator").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.status").value(409));

            verify(companyRepository, never()).save(any());
            verify(userRepository, never()).save(any());
        }

        @Test
        void missingCompanyNameAndPhoneReturn400() throws Exception {
            mockMvc.perform(post("/api/v1/auth/signup/operator").contentType(APPLICATION_JSON).content("""
                            {"name":"Omar","email":"omar@clean.com","password":"Password123","serviceArea":"Fayoum"}"""))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.message", containsString("companyName")))
                    .andExpect(jsonPath("$.message", containsString("phone")));

            verify(companyRepository, never()).save(any());
        }
    }

    // ---------- team member signup ----------

    @Nested
    @DisplayName("POST /api/v1/auth/signup/team-member")
    class TeamMemberSignup {

        private static final String BODY = """
                {"name":"Tamer Member","email":"tamer@clean.com","password":"Password123",
                 "phone":"01099999999","companyCode":" ABCD1234 "}""";

        @Test
        void validCodeOfApprovedCompanyCreatesPendingMember() throws Exception {
            Company company = new Company();
            company.setStatus("APPROVED");
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCode("ABCD1234")).thenReturn(Optional.of(company));

            mockMvc.perform(post("/api/v1/auth/signup/team-member").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isAccepted())
                    .andExpect(jsonPath("$.status").value("PENDING_APPROVAL"));

            ArgumentCaptor<User> user = ArgumentCaptor.forClass(User.class);
            verify(userRepository).save(user.capture());
            assertEquals("TEAM_MEMBER", user.getValue().getRole());
            assertEquals("PENDING_APPROVAL", user.getValue().getAccountStatus());
            assertSame(company, user.getValue().getCompany());
        }

        @Test
        void unknownCompanyCodeReturns400() throws Exception {
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCode("ABCD1234")).thenReturn(Optional.empty());

            mockMvc.perform(post("/api/v1/auth/signup/team-member").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.status").value(400))
                    .andExpect(jsonPath("$.message").value("Invalid company code"));

            verify(userRepository, never()).save(any());
        }

        @Test
        void codeOfNotYetApprovedCompanyReturns400() throws Exception {
            Company company = new Company();
            company.setStatus("PENDING");
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCode("ABCD1234")).thenReturn(Optional.of(company));

            mockMvc.perform(post("/api/v1/auth/signup/team-member").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.message").value("Invalid company code"));

            verify(userRepository, never()).save(any());
        }

        @Test
        void duplicateEmailReturns409() throws Exception {
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(true);

            mockMvc.perform(post("/api/v1/auth/signup/team-member").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.status").value(409));
        }

        @Test
        void blankCompanyCodeReturns400() throws Exception {
            mockMvc.perform(post("/api/v1/auth/signup/team-member").contentType(APPLICATION_JSON).content("""
                            {"name":"Tamer","email":"tamer@clean.com","password":"Password123",
                             "phone":"01099999999","companyCode":""}"""))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.message", containsString("companyCode")));
        }
    }

    // ---------- login ----------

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
        void wrongPasswordReturns401() throws Exception {
            when(userRepository.findByEmail("ana@test.com"))
                    .thenReturn(Optional.of(storedUser("ana@test.com", "CITIZEN", "ACTIVE")));

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"ana@test.com","password":"WrongPassword1"}"""))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.status").value(401))
                    .andExpect(jsonPath("$.error").value("Unauthorized"))
                    .andExpect(jsonPath("$.message").value("Invalid email or password"));
        }

        @Test
        void unknownEmailReturns401WithSameMessage() throws Exception {
            when(userRepository.findByEmail("ghost@test.com")).thenReturn(Optional.empty());

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"ghost@test.com","password":"Password123"}"""))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.message").value("Invalid email or password"));
        }

        @Test
        void pendingAccountReturns403() throws Exception {
            when(userRepository.findByEmail("omar@clean.com"))
                    .thenReturn(Optional.of(storedUser("omar@clean.com", "OPERATOR", "PENDING_APPROVAL")));

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"omar@clean.com","password":"Password123"}"""))
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.status").value(403))
                    .andExpect(jsonPath("$.error").value("Forbidden"))
                    .andExpect(jsonPath("$.message", containsString("PENDING_APPROVAL")));
        }

        @Test
        void blankFieldsReturn400() throws Exception {
            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"","password":""}"""))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.message", containsString("email")))
                    .andExpect(jsonPath("$.message", containsString("password")));
        }
    }

    // ---------- GET /api/v1/users/me ----------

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
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.status").value(401))
                    .andExpect(jsonPath("$.error").value("Unauthorized"));
        }

        @Test
        void garbageTokenReturns401() throws Exception {
            mockMvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer not.a.jwt"))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.message").value("Invalid or expired token"));
        }

        @Test
        void nonBearerSchemeReturns401() throws Exception {
            mockMvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, "Basic abc123"))
                    .andExpect(status().isUnauthorized());
        }

        @Test
        void tokenSignedWithAnotherKeyReturns401() throws Exception {
            String forged = Jwts.builder().subject("ana@test.com").claim("role", "CITIZEN")
                    .signWith(Jwts.SIG.HS256.key().build()).compact();

            mockMvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + forged))
                    .andExpect(status().isUnauthorized());
        }

        @Test
        void tokenOfDeletedUserReturns401() throws Exception {
            User user = storedUser("gone@test.com", "CITIZEN", "ACTIVE");
            when(userRepository.findByEmail("gone@test.com")).thenReturn(Optional.empty());

            mockMvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(user)))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.message").value("User no longer exists"));
        }
    }

    // ---------- GET /health ----------

    @Test
    @DisplayName("GET /health is public and returns { status: UP }")
    void healthIsPublic() throws Exception {
        mockMvc.perform(get("/health"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("UP"));
    }
}
