
package com.cleanops;

import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.AreaStatsController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.*;
import com.cleanops.security.JwtService;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.hamcrest.Matchers;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(AreaStatsController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class AreaStatsControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean AreaRepository areas;
    @MockBean ReportRepository reports;
    @MockBean UserRepository users;

    @Test void matchesSeedExpectedOutputAndExcludesCancelled() throws Exception {
        User citizen = citizen();
        Area area = area("Heliopolis District");
        Category plastic = new Category();
        plastic.setName("Plastic");
        Report resolved = report(area, citizen, ReportStatus.RESOLVED, "2026-12-05T09:00:05Z");
        resolved.setResolvedAt(Instant.parse("2026-12-05T14:30:00Z"));
        resolved.setCategory(plastic);
        Report pending = report(area, citizen, ReportStatus.PENDING_AI, "2026-12-06T09:00:00Z");
        Report cancelled = report(area, citizen, ReportStatus.CANCELLED, "2026-12-07T09:00:00Z");
        cancelled.setCategory(plastic);
        when(reports.findAll()).thenReturn(List.of(resolved, pending, cancelled));

        mvc.perform(get("/api/v1/stats/area").param("areaId", area.getId().toString())
                        .header("Authorization", token(citizen)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.areaName").value("Heliopolis District"))
                .andExpect(jsonPath("$.totalReports").value(2))
                .andExpect(jsonPath("$.resolvedReports").value(1))
                .andExpect(jsonPath("$.activeReports").value(1))
                .andExpect(jsonPath("$.resolutionRatePct").value(50.0))
                .andExpect(jsonPath("$.avgCleanupHours").value(5.5))
                .andExpect(jsonPath("$.topCategories[0].categoryName").value("Plastic"))
                .andExpect(jsonPath("$.topCategories[0].sharePct").value(50.0))
                .andExpect(jsonPath("$.topCategories[1].categoryName").value("UNCLASSIFIED"))
                .andExpect(jsonPath("$.topCategories[1].reportCount").value(1));
    }

    @Test void emptyAreaReturnsZeros() throws Exception {
        Area area = area("Empty");
        mvc.perform(get("/api/v1/stats/area").param("areaId", area.getId().toString())
                        .header("Authorization", token(citizen())))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalReports").value(0))
                .andExpect(jsonPath("$.resolutionRatePct").value(0.0))
                .andExpect(jsonPath("$.avgCleanupHours").value(0.0))
                .andExpect(jsonPath("$.topCategories", Matchers.hasSize(0)));
    }

    @Test void unknownAreaReturns404() throws Exception {
        mvc.perform(get("/api/v1/stats/area").param("areaId", UUID.randomUUID().toString())
                        .header("Authorization", token(citizen())))
                .andExpect(status().isNotFound());
    }

    @Test void defaultsToAreaOfLatestReport() throws Exception {
        User citizen = citizen();
        Area older = area("Older");
        Area latest = area("Latest");
        when(reports.findAll()).thenReturn(List.of(
                report(older, citizen, ReportStatus.SUBMITTED, "2026-12-01T09:00:00Z"),
                report(latest, citizen, ReportStatus.SUBMITTED, "2026-12-02T09:00:00Z")));

        mvc.perform(get("/api/v1/stats/area").header("Authorization", token(citizen)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.areaName").value("Latest"));
    }

    @Test void fallsBackToFirstActiveArea() throws Exception {
        Area inactive = area("A inactive");
        inactive.setActive(false);
        Area active = area("B active");
        when(areas.findAll()).thenReturn(List.of(inactive, active));

        mvc.perform(get("/api/v1/stats/area").header("Authorization", token(citizen())))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.areaName").value("B active"));
    }

    private User citizen() {
        User user = new User();
        ReflectionTestUtils.setField(user, "id", UUID.randomUUID());
        user.setRole(Role.CITIZEN);
        user.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(user.getId())).thenReturn(Optional.of(user));
        return user;
    }

    private Area area(String name) {
        Area area = new Area();
        ReflectionTestUtils.setField(area, "id", UUID.randomUUID());
        area.setName(name);
        area.setActive(true);
        when(areas.findById(area.getId())).thenReturn(Optional.of(area));
        return area;
    }

    private Report report(Area area, User citizen, ReportStatus status, String createdAt) {
        Location location = new Location();
        location.setArea(area);
        Report report = new Report();
        report.setLocation(location);
        report.setCitizen(citizen);
        report.setStatus(status);
        report.setCreatedAt(Instant.parse(createdAt));
        return report;
    }

    private String token(User user) {
        return "Bearer " + jwt.generateToken(user.getId(), user.getRole().name(),
                AccountStatus.ACTIVE.name(), null, null);
    }
}
