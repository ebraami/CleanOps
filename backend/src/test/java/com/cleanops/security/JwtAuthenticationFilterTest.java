package com.cleanops.security;

import com.cleanops.model.AccountStatus;
import com.cleanops.model.Role;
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

    @Test
    @DisplayName("SEC-01: Requests without Authorization header must return 401 ProblemDetail")
    public void shouldRejectRequestWithoutToken() throws Exception {
        mockMvc.perform(get("/api/v1/users/me"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.detail").value("Authentication required"))
                .andExpect(jsonPath("$.instance").value("/api/v1/users/me"));
    }

    @Test
    @DisplayName("SEC-02: Requests with forged/invalid Bearer token must return 401 ProblemDetail")
    public void shouldRejectRequestWithForgedToken() throws Exception {
        mockMvc.perform(get("/api/v1/users/me")
                .header("Authorization", "Bearer fake_forged_token_xyz"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"))
                .andExpect(jsonPath("$.detail").value("Missing, invalid, or expired bearer token"));
    }

    @Test
    @DisplayName("SEC-03: Requests with non-Bearer scheme must return 401 ProblemDetail")
    public void shouldRejectNonBearerScheme() throws Exception {
        mockMvc.perform(get("/api/v1/users/me")
                .header("Authorization", "Basic dXNlcjpwYXNz"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"));
    }

    @Test
    @DisplayName("SEC-04: PENDING_APPROVAL token cannot access STATUS_ACTIVE endpoints")
    public void shouldForbidPendingApprovalOnActiveRoute() throws Exception {
        String token = jwtService.generateToken(
                UUID.randomUUID(), Role.TEAM_MEMBER.name(), AccountStatus.PENDING_APPROVAL.name(),
                UUID.randomUUID(), null);

        mockMvc.perform(get("/api/v1/users/me")
                .header("Authorization", "Bearer " + token))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403))
                .andExpect(jsonPath("$.code").value("FORBIDDEN"))
                .andExpect(jsonPath("$.detail").value("Access denied"));
    }
}
