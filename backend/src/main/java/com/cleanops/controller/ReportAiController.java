package com.cleanops.controller;

import com.cleanops.ai.AiDetectUrlClient;
import com.cleanops.dto.ReportResponse;
import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.CategoryRepository;
import com.cleanops.repository.ReportRepository;
import com.cleanops.repository.UserRepository;
import java.math.RoundingMode;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.bind.annotation.*;

/** Manual Operations Manager retry of the AI analysis. */
@RestController
@RequestMapping("/api/v1/reports")
public class ReportAiController {
    private final ReportRepository reports;
    private final UserRepository users;
    private final CategoryRepository categories;
    private final AiDetectUrlClient ai;
    private final ReportQueryController queries;
    private final TransactionTemplate transaction;

    public ReportAiController(ReportRepository reports, UserRepository users, CategoryRepository categories,
            AiDetectUrlClient ai, ReportQueryController queries, PlatformTransactionManager transactionManager) {
        this.reports = reports;
        this.users = users;
        this.categories = categories;
        this.ai = ai;
        this.queries = queries;
        this.transaction = new TransactionTemplate(transactionManager);
    }

    @PostMapping("/{reportId}/retry-ai")
    public ReportResponse retry(Authentication authentication,
            @PathVariable UUID reportId) {
        UUID callerId;
        try {
            callerId = UUID.fromString(authentication.getName());
        } catch (RuntimeException ex) {
            throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Invalid user identity");
        }
        User caller = users.findById(callerId).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "User not found"));
        if (caller.getRole() != Role.OPERATIONS_MANAGER || caller.getAccountStatus() != AccountStatus.ACTIVE) {
            throw forbidden("Only an active Operations Manager can retry the AI analysis");
        }

        String photoUrl = transaction.execute(tx -> {
            Report report = reports.findById(reportId).orElseThrow(ReportAiController::notFound);
            verifyOwnerAndActive(report, callerId);
            requireRetryable(report);
            if (report.getImage() == null || report.getImage().getPhotoUrl() == null) {
                throw conflict("Report has no photo to analyze");
            }
            return report.getImage().getPhotoUrl();
        });

        // No database transaction or lock is held while waiting for the AI service.
        Optional<AiDetectUrlClient.Severity> result = ai.detect(photoUrl);

        transaction.executeWithoutResult(tx -> {
            Report report = reports.findByIdForUpdate(reportId).orElseThrow(ReportAiController::notFound);
            verifyOwnerAndActive(report, callerId);
            requireRetryable(report);
            if (result.isPresent()) {
                apply(report, result.get());
            } else if (report.getStatus() == ReportStatus.SUBMITTED) {
                report.setStatus(ReportStatus.PENDING_AI);
            }
            reports.save(report);
        });

        return queries.detail(authentication, reportId);
    }

    private static void verifyOwnerAndActive(Report report, UUID callerId) {
        Location loc = report.getLocation();
        Area area = loc == null ? null : loc.getArea();
        CleaningTeam team = area == null ? null : area.getTeam();
        User owner = team == null ? null : team.getOperationsManager();
        if (owner == null || !owner.getId().equals(callerId)) {
            throw forbidden("This report is outside your area");
        }
        if (area != null && Boolean.FALSE.equals(area.getActive())) {
            throw conflict("Service area is inactive");
        }
        if (team != null && Boolean.FALSE.equals(team.getActive())) {
            throw conflict("Cleaning team is inactive");
        }
        if (area != null && area.getCompany() != null && Boolean.FALSE.equals(area.getCompany().getActive())) {
            throw conflict("Company account is deactivated");
        }
    }

    private static void requireRetryable(Report report) {
        if (report.getStatus() == ReportStatus.CANCELLED) {
            throw conflict("Cancelled reports cannot be analyzed");
        }
        if (report.getStatus() == ReportStatus.RESOLVED || report.getStatus() == ReportStatus.PENDING_REVIEW) {
            throw conflict("Resolved or pending-review reports cannot be re-analyzed");
        }
        boolean alreadyAnalyzed = report.getSeverityScore() != null
                && report.getSeverityLevel() != null
                && report.getPriority() != null;
        if (report.getStatus() != ReportStatus.PENDING_AI && alreadyAnalyzed) {
            throw conflict("This report has already been analyzed");
        }
    }

    private void apply(Report report, AiDetectUrlClient.Severity severity) {
        Category category = severity.dominantClass() == null ? null : categories.findAll().stream()
                .filter(c -> Boolean.TRUE.equals(c.getActive())
                        && c.getName().equalsIgnoreCase(severity.dominantClass()))
                .findFirst()
                .orElse(null);
        report.setCategory(category);
        report.setSeverityScore(severity.score().setScale(2, RoundingMode.HALF_UP));
        report.setSeverityLevel(severity.level());
        report.setPriority(switch (severity.level()) {
            case CRITICAL -> Priority.URGENT;
            case HIGH -> Priority.HIGH;
            case MEDIUM -> Priority.NORMAL;
            case LOW -> Priority.LOW;
        });
        // A dispatched report keeps its operational status.
        if (report.getStatus() == ReportStatus.PENDING_AI || report.getStatus() == ReportStatus.SUBMITTED) {
            report.setStatus(ReportStatus.ANALYZED);
        }
    }

    private static ApiException notFound() {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Report not found");
    }

    private static ApiException forbidden(String detail) {
        return new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, detail);
    }

    private static ApiException conflict(String detail) {
        return new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, detail);
    }
}
