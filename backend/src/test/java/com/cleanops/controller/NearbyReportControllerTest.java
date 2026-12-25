package com.cleanops.controller;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.model.*;
import com.cleanops.repository.*;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(controllers = ReportQueryController.class)
@AutoConfigureMockMvc(addFilters = false)
@Import(com.cleanops.exception.GlobalExceptionHandler.class)
class NearbyReportControllerTest {
    @Autowired MockMvc mvc;
    @MockBean ReportRepository reports;
    @MockBean UserRepository users;
    @MockBean AssignmentRepository assignments;
    @MockBean ProofRepository proofs;

    @Test void returnsOnlyReportsInRadiusNearestFirst() throws Exception {
        Report far = report(30.01);
        Report second = report(30.0003);
        Report first = report(30.0001);
        when(reports.findByStatusInWithLocation(anyCollection())).thenReturn(List.of(far, second, first));

        mvc.perform(get("/api/v1/reports/nearby?lat=30&lng=31").principal(login(Role.CITIZEN)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].id").value(first.getId().toString()))
                .andExpect(jsonPath("$[1].id").value(second.getId().toString()))
                .andExpect(jsonPath("$[0].citizen").doesNotExist());

        verify(reports).findByStatusInWithLocation(argThat(s ->
                s.contains(ReportStatus.PENDING_REVIEW)
                        && !s.contains(ReportStatus.RESOLVED)
                        && !s.contains(ReportStatus.CANCELLED)));
    }

    @Test void rejectsRadiusOutOfRange() throws Exception {
        mvc.perform(get("/api/v1/reports/nearby?lat=30&lng=31&radiusMeters=501").principal(login(Role.CITIZEN)))
                .andExpect(status().isBadRequest());
        verifyNoInteractions(reports);
    }

    @Test void forbidsTeamMember() throws Exception {
        mvc.perform(get("/api/v1/reports/nearby?lat=30&lng=31").principal(login(Role.TEAM_MEMBER)))
                .andExpect(status().isForbidden());
        verifyNoInteractions(reports);
    }

    private UsernamePasswordAuthenticationToken login(Role role) {
        UUID id = UUID.randomUUID();
        User user = new User();
        user.setId(id);
        user.setRole(role);
        when(users.findById(id)).thenReturn(Optional.of(user));
        return new UsernamePasswordAuthenticationToken(id, null, List.of());
    }

    private static Report report(double latitude) {
        Location location = new Location();
        location.setLatitude(latitude);
        location.setLongitude(31.0);
        Report report = new Report();
        report.setId(UUID.randomUUID());
        report.setLocation(location);
        return report;
    }
}