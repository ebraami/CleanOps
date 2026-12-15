package com.cleanops.security;

import com.cleanops.model.AccountStatus;
import com.cleanops.model.AuthProvider;
import com.cleanops.model.Role;
import com.cleanops.model.User;
import com.cleanops.repository.UserRepository;
import java.util.UUID;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.web.servlet.MockMvc;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
public class JwtAuthenticationFilterTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private JwtService jwtService;

    @Autowired
    private UserRepository users;

    private User createUser(AccountStatus accountStatus) {
        User user = new User();
        user.setFullName("Test User");
        user.setEmail("test-" + UUID.randomUUID() + "@example.com");
        user.setPasswordHash("unused-test-password");
        user.setAuthProvider(AuthProvider.LOCAL);
        user.setRole(Role.TEAM_MEMBER);
        user.setAccountStatus(accountStatus);
        return users.save(user);
    }

    @Test
    @DisplayName("SEC-01: Requests without Authorization header must return 401")
    public void shouldRejectRequestWithoutToken() throws Exception {
        mockMvc.perform(get("/api/v1/users/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.detail").value("Authentication required"))
                .andExpect(jsonPath("$.instance").value("/api/v1/users/me"));
    }

    @Test
    @DisplayName("SEC-02: Invalid Bearer token must return 401")
    public void shouldRejectRequestWithForgedToken() throws Exception {
        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer fake_forged_token_xyz"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.detail")
                        .value("Missing, invalid, or expired bearer token"));
    }

    @Test
    @DisplayName("SEC-03: Non-Bearer scheme must return 401")
    public void shouldRejectNonBearerScheme() throws Exception {
        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Basic dXNlcjpwYXNz"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"));
    }

    @Test
    @DisplayName("SEC-04: Pending user cannot access active-only endpoints")
    public void shouldForbidPendingApprovalOnActiveRoute() throws Exception {
        User user = createUser(AccountStatus.PENDING_APPROVAL);
        String token = jwtService.generateToken(user);

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403))
                .andExpect(jsonPath("$.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.detail").value("Access denied"));
    }

    @Test
    @DisplayName("SEC-05: Deleted user cannot use an old JWT")
    public void shouldRejectTokenAfterUserDeletion() throws Exception {
        User user = createUser(AccountStatus.ACTIVE);
        String token = jwtService.generateToken(user);

        user.setAccountStatus(AccountStatus.DELETED);
        users.save(user);

        mockMvc.perform(get("/api/v1/users/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"));
    }
}