
package com.cleanops;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.ReportQueryController;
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

@WebMvcTest(ReportQueryController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class ReportQueryControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean ReportRepository reports;
    @MockBean UserRepository users;
    @MockBean AssignmentRepository assignments;
    @MockBean ProofRepository proofs;

    @Test void citizenListContainsOnlyOwnReportsNewestFirst() throws Exception {
        User owner = user(Role.CITIZEN);
        Report older = report(owner, ReportStatus.RESOLVED, "2026-12-01T10:00:00Z");
        Report newer = report(owner, ReportStatus.SUBMITTED, "2026-12-02T10:00:00Z");
        Report other = report(user(Role.CITIZEN), ReportStatus.RESOLVED, "2026-12-03T10:00:00Z");
        when(reports.findAll()).thenReturn(List.of(older, other, newer));

        mvc.perform(get("/api/v1/reports").header("Authorization", token(owner)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", Matchers.hasSize(2)))
                .andExpect(jsonPath("$[0].id").value(newer.getId().toString()))
                .andExpect(jsonPath("$[1].id").value(older.getId().toString()));

        mvc.perform(get("/api/v1/reports").param("status", "RESOLVED").header("Authorization", token(owner)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", Matchers.hasSize(1)))
                .andExpect(jsonPath("$[0].id").value(older.getId().toString()));
    }

    @Test void crossUserAndCrossTenantDetailIsForbidden() throws Exception {
        Report report = stored(report(user(Role.CITIZEN), ReportStatus.ANALYZED, "2026-12-01T10:00:00Z"));
        User otherManager = user(Role.COMPANY_MANAGER);
        Company otherCompany = new Company();
        ReflectionTestUtils.setField(otherCompany, "id", UUID.randomUUID());
        otherManager.setCompany(otherCompany);

        for (User stranger : List.of(user(Role.CITIZEN), user(Role.OPERATIONS_MANAGER), otherManager,
                user(Role.TEAM_MEMBER))) {
            mvc.perform(get("/api/v1/reports/" + report.getId()).header("Authorization", token(stranger)))
                    .andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("FORBIDDEN"));
        }
    }

    @Test void scopedStaffAndAdminCanReadReport() throws Exception {
        Report report = stored(report(user(Role.CITIZEN), ReportStatus.ASSIGNED, "2026-12-01T10:00:00Z"));
        Area area = report.getLocation().getArea();
        User ops = area.getTeam().getOperationsManager();
        User manager = user(Role.COMPANY_MANAGER);
        manager.setCompany(area.getCompany());
        User member = user(Role.TEAM_MEMBER);
        member.setTeam(area.getTeam());
        Assignment assignment = new Assignment();
        assignment.setTeam(area.getTeam());
        when(assignments.findTopByReport_IdOrderByAssignedAtDesc(report.getId()))
                .thenReturn(Optional.of(assignment));

        for (User caller : List.of(ops, manager, member, user(Role.PLATFORM_ADMIN))) {
            mvc.perform(get("/api/v1/reports/" + report.getId()).header("Authorization", token(caller)))
                    .andExpect(status().isOk());
        }
    }

    @Test void proofViewHidesCleanerPersonalData() throws Exception {
        User owner = user(Role.CITIZEN);
        Report report = stored(report(owner, ReportStatus.RESOLVED, "2026-12-01T10:00:00Z"));
        User cleaner = user(Role.TEAM_MEMBER);
        cleaner.setFullName("Secret Cleaner");
        cleaner.setPhone("01000000000");
        Proof proof = new Proof();
        proof.setSubmittedBy(cleaner);
        proof.setPhotoUrl("https://example.com/after.jpg");
        when(proofs.findByReport_IdOrderBySubmittedAtAsc(report.getId())).thenReturn(List.of(proof));

        mvc.perform(get("/api/v1/reports/" + report.getId()).header("Authorization", token(owner)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.proofs[0].photoUrl").value("https://example.com/after.jpg"))
                .andExpect(jsonPath("$.proofs[0].submittedBy").doesNotExist())
                .andExpect(content().string(Matchers.not(Matchers.containsString("Secret Cleaner"))))
                .andExpect(content().string(Matchers.not(Matchers.containsString("01000000000"))))
                .andExpect(content().string(Matchers.not(Matchers.containsString(cleaner.getId().toString()))));
    }

    @Test void unknownReportReturns404() throws Exception {
        mvc.perform(get("/api/v1/reports/" + UUID.randomUUID()).header("Authorization", token(user(Role.CITIZEN))))
                .andExpect(status().isNotFound());
    }

    @Test void ownerReopensResolvedReportOnlyOnce() throws Exception {
        User owner = user(Role.CITIZEN);
        Report report = stored(report(owner, ReportStatus.RESOLVED, "2026-12-01T10:00:00Z"));
        String url = "/api/v1/reports/" + report.getId() + "/reopen";

        mvc.perform(post(url).header("Authorization", token(owner)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("REOPENED"));
        mvc.perform(post(url).header("Authorization", token(owner)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
    }

    @Test void nonOwnerCannotReopen() throws Exception {
        Report report = stored(report(user(Role.CITIZEN), ReportStatus.RESOLVED, "2026-12-01T10:00:00Z"));
        mvc.perform(post("/api/v1/reports/" + report.getId() + "/reopen")
                        .header("Authorization", token(user(Role.CITIZEN))))
                .andExpect(status().isForbidden());
        verify(reports, never()).save(any(Report.class));
    }

    private User user(Role role) {
        User user = new User();
        ReflectionTestUtils.setField(user, "id", UUID.randomUUID());
        user.setRole(role);
        user.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(user.getId())).thenReturn(Optional.of(user));
        return user;
    }

    private Report report(User citizen, ReportStatus status, String createdAt) {
        Company company = new Company();
        ReflectionTestUtils.setField(company, "id", UUID.randomUUID());
        company.setActive(true);
        CleaningTeam team = new CleaningTeam();
        ReflectionTestUtils.setField(team, "id", UUID.randomUUID());
        team.setActive(true);
        team.setOperationsManager(user(Role.OPERATIONS_MANAGER));
        Area area = new Area();
        ReflectionTestUtils.setField(area, "id", UUID.randomUUID());
        area.setCompany(company);
        area.setTeam(team);
        area.setActive(true);
        area.setName("Heliopolis");
        Location location = new Location();
        location.setArea(area);
        location.setLatitude(30.1);
        location.setLongitude(31.3);
        Image image = new Image();
        image.setPhotoUrl("https://example.com/before.jpg");
        Report report = new Report();
        ReflectionTestUtils.setField(report, "id", UUID.randomUUID());
        report.setCitizen(citizen);
        report.setLocation(location);
        report.setImage(image);
        report.setStatus(status);
        report.setCreatedAt(Instant.parse(createdAt));
        return report;
    }

    private Report stored(Report report) {
        when(reports.findById(report.getId())).thenReturn(Optional.of(report));
        when(reports.findByIdForUpdate(report.getId())).thenReturn(Optional.of(report));
        when(reports.save(report)).thenReturn(report);
        return report;
    }

    private String token(User user) {
        return "Bearer " + jwt.generateToken(user.getId(), user.getRole().name(),
                AccountStatus.ACTIVE.name(), null, null);
    }
}
