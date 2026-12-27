package com.cleanops;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.ai.AiDetectUrlClient;
import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.ReportAiController;
import com.cleanops.controller.ReportQueryController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.*;
import com.cleanops.security.JwtService;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.PlatformTransactionManager;

@WebMvcTest({ReportAiController.class, ReportQueryController.class})
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class ReportAiControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean ReportRepository reports;
    @MockBean UserRepository users;
    @MockBean CategoryRepository categories;
    @MockBean AssignmentRepository assignments;
    @MockBean ProofRepository proofs;
    @MockBean AiDetectUrlClient ai;
    @MockBean PlatformTransactionManager transactionManager;

    @Test void successfulRetryMovesPendingReportToAnalyzed() throws Exception {
        User ops = user(Role.OPERATIONS_MANAGER);
        Report report = report(ops, ReportStatus.PENDING_AI);
        aiSucceeds();

        mvc.perform(post(url(report)).header("Authorization", token(ops)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ANALYZED"))
                .andExpect(jsonPath("$.categoryName").value("Plastic"))
                .andExpect(jsonPath("$.severityLevel").value("CRITICAL"))
                .andExpect(jsonPath("$.priority").value("URGENT"));
    }

    @Test void dispatchedReportKeepsItsStatus() throws Exception {
        User ops = user(Role.OPERATIONS_MANAGER);
        Report report = report(ops, ReportStatus.ASSIGNED);
        aiSucceeds();

        mvc.perform(post(url(report)).header("Authorization", token(ops)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ASSIGNED"))
                .andExpect(jsonPath("$.priority").value("URGENT"));
    }

    @Test void aiFailureKeepsReportPending() throws Exception {
        User ops = user(Role.OPERATIONS_MANAGER);
        Report report = report(ops, ReportStatus.PENDING_AI);
        when(ai.detect(any())).thenReturn(Optional.empty());

        mvc.perform(post(url(report)).header("Authorization", token(ops)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("PENDING_AI"))
                .andExpect(jsonPath("$.priority").isEmpty());
    }

    @Test void managerOfAnotherAreaIsForbidden() throws Exception {
        Report report = report(user(Role.OPERATIONS_MANAGER), ReportStatus.PENDING_AI);

        mvc.perform(post(url(report)).header("Authorization", token(user(Role.OPERATIONS_MANAGER))))
                .andExpect(status().isForbidden());
        verify(ai, never()).detect(any());
    }

    @Test void nonOperationsManagerIsForbidden() throws Exception {
        Report report = report(user(Role.OPERATIONS_MANAGER), ReportStatus.PENDING_AI);

        mvc.perform(post(url(report)).header("Authorization", token(user(Role.CITIZEN))))
                .andExpect(status().isForbidden());
        verify(ai, never()).detect(any());
    }

    @Test void cancelledReportReturns409() throws Exception {
        User ops = user(Role.OPERATIONS_MANAGER);
        Report report = report(ops, ReportStatus.CANCELLED);

        mvc.perform(post(url(report)).header("Authorization", token(ops)))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
        verify(ai, never()).detect(any());
    }

    @Test void fullyAnalyzedReportReturns409() throws Exception {
        User ops = user(Role.OPERATIONS_MANAGER);
        Report report = report(ops, ReportStatus.ANALYZED);
        report.setCategory(new Category());
        report.setSeverityScore(BigDecimal.ONE);
        report.setSeverityLevel(SeverityLevel.LOW);
        report.setPriority(Priority.LOW);

        mvc.perform(post(url(report)).header("Authorization", token(ops)))
                .andExpect(status().isConflict());
        verify(ai, never()).detect(any());
    }

    private void aiSucceeds() {
        Category plastic = new Category();
        plastic.setName("Plastic");
        when(categories.findAll()).thenReturn(List.of(plastic));
        when(ai.detect(any())).thenReturn(Optional.of(new AiDetectUrlClient.Severity(
                new BigDecimal("8.1"), SeverityLevel.CRITICAL, "plastic")));
    }

    private User user(Role role) {
        User user = new User();
        ReflectionTestUtils.setField(user, "id", UUID.randomUUID());
        user.setRole(role);
        user.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(user.getId())).thenReturn(Optional.of(user));
        return user;
    }

    private Report report(User ops, ReportStatus status) {
        CleaningTeam team = new CleaningTeam();
        team.setActive(true);
        team.setOperationsManager(ops);
        Area area = new Area();
        ReflectionTestUtils.setField(area, "id", UUID.randomUUID());
        area.setName("Heliopolis");
        area.setActive(true);
        area.setTeam(team);
        Location location = new Location();
        location.setArea(area);
        location.setLatitude(30.1);
        location.setLongitude(31.3);
        Image image = new Image();
        image.setPhotoUrl("https://example.com/before.jpg");
        Report report = new Report();
        ReflectionTestUtils.setField(report, "id", UUID.randomUUID());
        report.setCitizen(user(Role.CITIZEN));
        report.setLocation(location);
        report.setImage(image);
        report.setStatus(status);
        when(reports.findById(report.getId())).thenReturn(Optional.of(report));
        when(reports.findByIdForUpdate(report.getId())).thenReturn(Optional.of(report));
        when(proofs.findByReport_IdOrderBySubmittedAtAsc(report.getId())).thenReturn(List.of());
        return report;
    }

    private String url(Report report) {
        return "/api/v1/reports/" + report.getId() + "/retry-ai";
    }

    private String token(User user) {
        return "Bearer " + jwt.generateToken(user.getId(), user.getRole().name(),
                AccountStatus.ACTIVE.name(), null, null);
    }
}
