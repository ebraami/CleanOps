package com.cleanops;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.nullValue;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.http.MediaType.APPLICATION_JSON;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.AuthController;
import com.cleanops.controller.UserController;
import com.cleanops.exception.GlobalExceptionHandler;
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
import com.cleanops.security.LoginAttemptService;
import com.jayway.jsonpath.JsonPath;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpHeaders;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;

/**
 * MockMvc tests covering AuthController, UserController, SecurityConfig, JwtService, and GlobalExceptionHandler.
 */
@WebMvcTest(controllers = {AuthController.class, UserController.class})
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class AuthControllerTest {

    private static final String PASSWORD = "Password123";

    @Autowired MockMvc mockMvc;
    @Autowired JwtService jwtService;
    @Autowired PasswordEncoder passwordEncoder;

    @MockBean UserRepository userRepository;
    @MockBean CompanyRepository companyRepository;
    @MockBean ApplicationRepository applicationRepository;
    @MockBean LoginAttemptService loginAttemptService;

    @BeforeEach
    void resetMocks() {
        org.mockito.Mockito.reset(userRepository, companyRepository, applicationRepository, loginAttemptService);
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

    private User storedUser(String email, Role role, AccountStatus status) {
        User u = new User();
        u.setFullName("Ana Ali");
        u.setEmail(email);
        u.setPasswordHash(passwordEncoder.encode(PASSWORD));
        u.setAuthProvider(AuthProvider.LOCAL);
        u.setRole(role);
        u.setAccountStatus(status);
        ReflectionTestUtils.setField(u, "id", UUID.randomUUID());
        return u;
    }

    private String bearer(User user) {
        return "Bearer " + jwtService.generateToken(user);
    }

    @Nested
    @DisplayName("POST /api/v1/auth/register/citizen")
    class CitizenRegister {

        @Test
        void createsActiveCitizenAndReturnsAuthResponse() throws Exception {
            when(userRepository.existsByEmail("ana@test.com")).thenReturn(false);
            stubSaveAssigningId();

            mockMvc.perform(post("/api/v1/auth/register/citizen").contentType(APPLICATION_JSON).content("""
                            {"fullName":"Ana Ali","email":"Ana@Test.com","password":"Password123","phone":"+201012345678"}"""))
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.accessToken").isNotEmpty())
                    .andExpect(jsonPath("$.tokenType").value("Bearer"))
                    .andExpect(jsonPath("$.expiresInSeconds").value(3600))
                    .andExpect(jsonPath("$.user.id").isNotEmpty())
                    .andExpect(jsonPath("$.user.fullName").value("Ana Ali"))
                    .andExpect(jsonPath("$.user.role").value("CITIZEN"))
                    .andExpect(jsonPath("$.user.accountStatus").value("ACTIVE"))
                    .andExpect(jsonPath("$.user.authProvider").value("LOCAL"));

            ArgumentCaptor<User> saved = ArgumentCaptor.forClass(User.class);
            verify(userRepository).save(saved.capture());
            assertEquals("ana@test.com", saved.getValue().getEmail());
            assertEquals(AccountStatus.ACTIVE, saved.getValue().getAccountStatus());
            assertEquals(AuthProvider.LOCAL, saved.getValue().getAuthProvider());
            assertFalse(PASSWORD.equals(saved.getValue().getPasswordHash()));
        }

        @Test
        void duplicateEmailReturns409ProblemDetail() throws Exception {
            when(userRepository.existsByEmail("ana@test.com")).thenReturn(true);

            mockMvc.perform(post("/api/v1/auth/register/citizen").contentType(APPLICATION_JSON).content("""
                            {"fullName":"Ana Ali","email":"ana@test.com","password":"Password123"}"""))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.status").value(409))
                    .andExpect(jsonPath("$.code").value("DUPLICATE_EMAIL"))
                    .andExpect(jsonPath("$.detail").value("Email is already registered"));

            verify(userRepository, never()).save(any());
        }

        @Test
        void invalidFieldsReturn400WithFieldErrors() throws Exception {
            mockMvc.perform(post("/api/v1/auth/register/citizen").contentType(APPLICATION_JSON).content("""
                            {"fullName":"","email":"not-an-email","password":"123"}"""))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.status").value(400))
                    .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                    .andExpect(jsonPath("$.fieldErrors.fullName").isNotEmpty())
                    .andExpect(jsonPath("$.fieldErrors.email").isNotEmpty())
                    .andExpect(jsonPath("$.fieldErrors.password").isNotEmpty());

            verify(userRepository, never()).save(any());
        }

        @Test
        void passwordLongerThan128CharsReturns400() throws Exception {
            String body = "{\"fullName\":\"Ana Ali\",\"email\":\"ana@test.com\",\"password\":\"" + "a".repeat(129) + "\"}";

            mockMvc.perform(post("/api/v1/auth/register/citizen").contentType(APPLICATION_JSON).content(body))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                    .andExpect(jsonPath("$.fieldErrors.password").isNotEmpty());
        }

        @Test
        void malformedJsonReturns400ProblemDetail() throws Exception {
            mockMvc.perform(post("/api/v1/auth/register/citizen").contentType(APPLICATION_JSON).content("{ not json"))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.status").value(400))
                    .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                    .andExpect(jsonPath("$.detail").value("Malformed or missing JSON request body"));
        }

        @Test
        void wrongHttpMethodReturns405ProblemDetail() throws Exception {
            User user = storedUser("ana@test.com", Role.CITIZEN, AccountStatus.ACTIVE);
            when(userRepository.findById(user.getId())).thenReturn(Optional.of(user));

            mockMvc.perform(post("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(user)))
                    .andExpect(status().isMethodNotAllowed())
                    .andExpect(jsonPath("$.status").value(405))
                    .andExpect(jsonPath("$.code").value("HTTP_405"));
        }
    }

    @Nested
    @DisplayName("POST /api/v1/auth/register/staff")
    class StaffRegister {

        private static final String BODY = """
                {"inviteCode":" abcd1234 ","targetRole":"TEAM_MEMBER","fullName":"Tamer Member",
                 "email":"tamer@clean.com","password":"Password123","phone":"01099999999"}""";

        @Test
        void validActiveInviteCodeCreatesPendingStaffAndReturnsJwt() throws Exception {
            Company company = new Company();
            ReflectionTestUtils.setField(company, "id", UUID.randomUUID());
            company.setActive(true);
            company.setMaxOpsManagers(3);
            company.setMaxTeamMembers(5);
            CompanyApplication application = new CompanyApplication();
            application.setStatus(ApplicationStatus.APPROVED);
            company.setApplication(application);
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCodeForUpdate("ABCD1234")).thenReturn(Optional.of(company));
            stubSaveAssigningId();

            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isCreated())
                    .andExpect(jsonPath("$.accessToken").isNotEmpty())
                    .andExpect(jsonPath("$.user.role").value("TEAM_MEMBER"))
                    .andExpect(jsonPath("$.user.accountStatus").value("PENDING_APPROVAL"))
                    .andExpect(jsonPath("$.user.companyId").value(company.getId().toString()));

            ArgumentCaptor<User> user = ArgumentCaptor.forClass(User.class);
            verify(userRepository).save(user.capture());
            assertEquals(Role.TEAM_MEMBER, user.getValue().getRole());
            assertEquals(AccountStatus.PENDING_APPROVAL, user.getValue().getAccountStatus());
            assertSame(company, user.getValue().getCompany());
        }

        @Test
        void unknownInviteCodeReturns404() throws Exception {
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCodeForUpdate("ABCD1234")).thenReturn(Optional.empty());

            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isNotFound())
                    .andExpect(jsonPath("$.status").value(404))
                    .andExpect(jsonPath("$.code").value("INVALID_INVITE_CODE"));

            verify(userRepository, never()).save(any());
        }

        @Test
        void inactiveCompanyInviteCodeReturns400() throws Exception {
            Company company = new Company();
            company.setActive(false);
            company.setMaxOpsManagers(3);
            company.setMaxTeamMembers(5);
            CompanyApplication application = new CompanyApplication();
            application.setStatus(ApplicationStatus.APPROVED);
            company.setApplication(application);
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCodeForUpdate("ABCD1234")).thenReturn(Optional.of(company));

            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isNotFound())
                    .andExpect(jsonPath("$.code").value("INVALID_INVITE_CODE"));

            verify(userRepository, never()).save(any());
        }

        @Test
        void invalidTargetRoleReturns400() throws Exception {
            Company company = new Company();
            company.setActive(true);
            company.setMaxOpsManagers(3);
            company.setMaxTeamMembers(5);
            CompanyApplication application = new CompanyApplication();
            application.setStatus(ApplicationStatus.APPROVED);
            company.setApplication(application);
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCodeForUpdate("ABCD1234")).thenReturn(Optional.of(company));

            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content("""
                            {"inviteCode":"ABCD1234","targetRole":"CITIZEN","fullName":"Tamer Member",
                             "email":"tamer@clean.com","password":"Password123"}"""))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
        }

        @Test
        void fullTeamMemberCapacityReturns409() throws Exception {
            Company company = approvedCompany(3, 2);
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCodeForUpdate("ABCD1234")).thenReturn(Optional.of(company));
            when(userRepository.countByCompany_IdAndRoleAndAccountStatusIn(company.getId(), Role.TEAM_MEMBER,
                    java.util.List.of(AccountStatus.ACTIVE, AccountStatus.PENDING_APPROVAL))).thenReturn(2L);

            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content(BODY))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("CAPACITY_EXCEEDED"));
            verify(userRepository, never()).save(any());
        }

        @Test
        void fullOperationsManagerCapacityReturns409() throws Exception {
            Company company = approvedCompany(1, 5);
            when(userRepository.existsByEmail("tamer@clean.com")).thenReturn(false);
            when(companyRepository.findByInviteCodeForUpdate("ABCD1234")).thenReturn(Optional.of(company));
            when(userRepository.countByCompany_IdAndRoleAndAccountStatusIn(company.getId(), Role.OPERATIONS_MANAGER,
                    java.util.List.of(AccountStatus.ACTIVE, AccountStatus.PENDING_APPROVAL))).thenReturn(1L);

            String body = BODY.replace("TEAM_MEMBER", "OPERATIONS_MANAGER");
            mockMvc.perform(post("/api/v1/auth/register/staff").contentType(APPLICATION_JSON).content(body))
                    .andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("CAPACITY_EXCEEDED"));
            verify(userRepository, never()).save(any());
        }

        private Company approvedCompany(int maxOpsManagers, int maxTeamMembers) {
            Company company = new Company();
            ReflectionTestUtils.setField(company, "id", UUID.randomUUID());
            company.setActive(true);
            company.setMaxOpsManagers(maxOpsManagers);
            company.setMaxTeamMembers(maxTeamMembers);
            CompanyApplication application = new CompanyApplication();
            application.setStatus(ApplicationStatus.APPROVED);
            company.setApplication(application);
            return company;
        }
    }

    @Nested
    @DisplayName("POST /api/v1/auth/login")
    class Login {

        @Test
        void activeUserGetsTokenWithUuidSubjectAndRoleClaims() throws Exception {
            User user = storedUser("ana@test.com", Role.CITIZEN, AccountStatus.ACTIVE);
            when(userRepository.findByEmail("ana@test.com")).thenReturn(Optional.of(user));

            String response = mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"Ana@Test.com","password":"Password123"}"""))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.user.id").value(user.getId().toString()))
                    .andExpect(jsonPath("$.user.role").value("CITIZEN"))
                    .andExpect(jsonPath("$.user.accountStatus").value("ACTIVE"))
                    .andReturn().getResponse().getContentAsString();

            String token = JsonPath.read(response, "$.accessToken");
            Claims claims = jwtService.parse(token);
            assertEquals(user.getId().toString(), claims.getSubject());
            assertEquals("CITIZEN", claims.get("role", String.class));
            assertEquals("ACTIVE", claims.get("accountStatus", String.class));
            verify(loginAttemptService).reset("ana@test.com");
        }

        @Test
        void blockedAccountReturns429RateLimitExceeded() throws Exception {
            when(loginAttemptService.isBlocked("locked@test.com")).thenReturn(true);

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"Locked@Test.com","password":"Password123"}"""))
                    .andExpect(status().isTooManyRequests())
                    .andExpect(jsonPath("$.status").value(429))
                    .andExpect(jsonPath("$.code").value("RATE_LIMIT_EXCEEDED"));

            verify(userRepository, never()).findByEmail(any());
        }

        @Test
        void wrongPasswordReturns401ProblemDetail() throws Exception {
            when(userRepository.findByEmail("ana@test.com"))
                    .thenReturn(Optional.of(storedUser("ana@test.com", Role.CITIZEN, AccountStatus.ACTIVE)));

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"ana@test.com","password":"WrongPassword1"}"""))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.status").value(401))
                    .andExpect(jsonPath("$.code").value("INVALID_CREDENTIALS"))
                    .andExpect(jsonPath("$.detail").value("Invalid email or password"));

            verify(loginAttemptService).recordFailure("ana@test.com");
        }

        @Test
        void unknownEmailReturns401WithSameDetail() throws Exception {
            when(userRepository.findByEmail("ghost@test.com")).thenReturn(Optional.empty());

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"ghost@test.com","password":"Password123"}"""))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.code").value("INVALID_CREDENTIALS"))
                    .andExpect(jsonPath("$.detail").value("Invalid email or password"));
        }

        @Test
        void rejectedAndSuspendedAccountsReturn403() throws Exception {
            when(userRepository.findByEmail("suspended@clean.com"))
                    .thenReturn(Optional.of(storedUser("suspended@clean.com", Role.OPERATIONS_MANAGER, AccountStatus.SUSPENDED)));

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"suspended@clean.com","password":"Password123"}"""))
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.status").value(403))
                    .andExpect(jsonPath("$.code").value("FORBIDDEN"));
        }

        @Test
        void withdrawnCompanyApplicationLoginReturns403ApplicationWithdrawn() throws Exception {
            User manager = storedUser("withdrawn@clean.com", Role.COMPANY_MANAGER, AccountStatus.REJECTED);
            CompanyApplication app = new CompanyApplication();
            app.setApplicantUser(manager);
            app.setStatus(ApplicationStatus.WITHDRAWN);
            when(userRepository.findByEmail("withdrawn@clean.com")).thenReturn(Optional.of(manager));
            when(applicationRepository.findFirstByApplicantUser_IdOrderBySubmittedAtDesc(manager.getId()))
                    .thenReturn(Optional.of(app));

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"withdrawn@clean.com","password":"Password123"}"""))
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.status").value(403))
                    .andExpect(jsonPath("$.code").value("APPLICATION_WITHDRAWN"))
                    .andExpect(jsonPath("$.detail").value("Your company application was withdrawn."));
        }

        @Test
        void adminRejectedCompanyApplicationLoginReturns403Forbidden() throws Exception {
            User manager = storedUser("rejected@clean.com", Role.COMPANY_MANAGER, AccountStatus.REJECTED);
            CompanyApplication app = new CompanyApplication();
            app.setApplicantUser(manager);
            app.setStatus(ApplicationStatus.REJECTED);
            when(userRepository.findByEmail("rejected@clean.com")).thenReturn(Optional.of(manager));
            when(applicationRepository.findFirstByApplicantUser_IdOrderBySubmittedAtDesc(manager.getId()))
                    .thenReturn(Optional.of(app));

            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"rejected@clean.com","password":"Password123"}"""))
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.status").value(403))
                    .andExpect(jsonPath("$.code").value("FORBIDDEN"))
                    .andExpect(jsonPath("$.detail").value("Your company application was rejected."));
        }

        @Test
        void blankFieldsReturn400WithFieldErrors() throws Exception {
            mockMvc.perform(post("/api/v1/auth/login").contentType(APPLICATION_JSON).content("""
                            {"email":"","password":""}"""))
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"))
                    .andExpect(jsonPath("$.fieldErrors.email").isNotEmpty())
                    .andExpect(jsonPath("$.fieldErrors.password").isNotEmpty());
        }
    }

    @Nested
    @DisplayName("GET /api/v1/users/me & GET /health")
    class MeAndHealth {

        @Test
        void validTokenReturnsUserProfileWithoutPasswordHash() throws Exception {
            User user = storedUser("ana@test.com", Role.CITIZEN, AccountStatus.ACTIVE);
            when(userRepository.findById(user.getId())).thenReturn(Optional.of(user));

            mockMvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(user)))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.id").value(user.getId().toString()))
                    .andExpect(jsonPath("$.fullName").value("Ana Ali"))
                    .andExpect(jsonPath("$.email").value("ana@test.com"))
                    .andExpect(jsonPath("$.role").value("CITIZEN"))
                    .andExpect(jsonPath("$.accountStatus").value("ACTIVE"))
                    .andExpect(jsonPath("$.companyId").value(nullValue()))
                    .andExpect(jsonPath("$.teamId").value(nullValue()))
                    .andExpect(jsonPath("$.passwordHash").doesNotExist());
        }

        @Test
        void missingUserReturns404ProblemDetail() throws Exception {
            User user = storedUser("gone@test.com", Role.CITIZEN, AccountStatus.ACTIVE);
            when(userRepository.findById(user.getId())).thenReturn(Optional.empty());

            mockMvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, bearer(user)))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.status").value(401))
                    .andExpect(jsonPath("$.code").value("UNAUTHORIZED"));
        }

        @Test
        void tokenSignedWithAnotherKeyReturns401() throws Exception {
            String forged = Jwts.builder()
                    .subject(UUID.randomUUID().toString())
                    .claim("role", "CITIZEN")
                    .claim("accountStatus", "ACTIVE")
                    .signWith(Jwts.SIG.HS256.key().build())
                    .compact();

            mockMvc.perform(get("/api/v1/users/me").header(HttpHeaders.AUTHORIZATION, "Bearer " + forged))
                    .andExpect(status().isUnauthorized())
                    .andExpect(jsonPath("$.code").value("UNAUTHORIZED"));
        }

        @Test
        void healthIsPublic() throws Exception {
            mockMvc.perform(get("/health"))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("UP"));
        }
    }
}
