package com.cleanops;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.OperationsStatsController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(OperationsStatsController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class OperationsStatsControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean UserRepository users;
    @MockBean JdbcTemplate jdbc;

    @Test void operationsManagerGetsSqlPayloadAndPendingReviewCount() throws Exception {
        UUID id=UUID.randomUUID();User manager=new User();manager.setRole(Role.OPERATIONS_MANAGER);manager.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(id)).thenReturn(Optional.of(manager));
        String payload = """
                {"opsManagerId":"%s","scopeAreas":[],"openBacklogCount":2,"pendingAiCount":1,"reopenedCount":0,
                 "reopenRatePct":0,"avgDispatchLagHours":0,"avgFieldWorkHours":0,"proofRejectionRatePct":0,
                 "openReportIssueTickets":0,"severityDistribution":[],"priorityDistribution":[]}
                """.formatted(id);
        doReturn(payload).when(jdbc).queryForObject(anyString(),eq(String.class),any(),any(),any());
        when(jdbc.queryForObject(contains("PENDING_REVIEW"),eq(Integer.class),eq(id))).thenReturn(3);
        mvc.perform(get("/api/v1/stats/operations").header("Authorization",token(id,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.opsManagerId").value(id.toString()))
                .andExpect(jsonPath("$.openBacklogCount").value(2)).andExpect(jsonPath("$.pendingProofReviewsCount").value(3));
        verify(jdbc).queryForObject(contains("join teams"),eq(Integer.class),eq(id));
    }

    @Test void nonOperationsRoleCannotReadOperationsKpis() throws Exception {
        UUID id=UUID.randomUUID();User citizen=new User();citizen.setRole(Role.CITIZEN);citizen.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(id)).thenReturn(Optional.of(citizen));
        mvc.perform(get("/api/v1/stats/operations").header("Authorization",token(id,Role.CITIZEN)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
        verifyNoInteractions(jdbc);
    }

    private String token(UUID id,Role role) { return "Bearer "+jwt.generateToken(id,role.name(),AccountStatus.ACTIVE.name(),null,null); }
}
