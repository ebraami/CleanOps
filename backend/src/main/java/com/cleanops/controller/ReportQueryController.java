
package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.AssignmentRepository;
import com.cleanops.repository.ProofRepository;
import com.cleanops.repository.ReportRepository;
import com.cleanops.repository.UserRepository;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** AC-11 scoped report list/detail and AC-13 reopen. */
@RestController
@RequestMapping("/api/v1/reports")
public class ReportQueryController {
    private final ReportRepository reports;
    private final UserRepository users;
    private final AssignmentRepository assignments;
    private final ProofRepository proofs;

    public ReportQueryController(ReportRepository reports, UserRepository users,
                                 AssignmentRepository assignments, ProofRepository proofs) {
        this.reports = reports;
        this.users = users;
        this.assignments = assignments;
        this.proofs = proofs;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public List<ReportResponse> list(Authentication authentication,
                                     @RequestParam(required = false) ReportStatus status) {
        User caller = currentUser(authentication);
        return reports.findAll().stream()
                .filter(r -> status == null || r.getStatus() == status)
                .filter(r -> visibleTo(caller, r))
                .sorted(Comparator.comparing(Report::getCreatedAt).reversed())
                .map(this::view)
                .toList();
    }

    @GetMapping("/{reportId}")
    @Transactional(readOnly = true)
    public ReportResponse detail(Authentication authentication, @PathVariable UUID reportId) {
        User caller = currentUser(authentication);
        Report report = reports.findById(reportId).orElseThrow(ReportQueryController::notFound);
        if (!visibleTo(caller, report)) {
            throw forbidden("You do not have access to this report");
        }
        return view(report);
    }

    @PostMapping("/{reportId}/reopen")
    @Transactional
    public ReportResponse reopen(Authentication authentication, @PathVariable UUID reportId) {
        User caller = currentUser(authentication);
        // The row lock serialises concurrent transitions (the schema has no version column).
        Report report = reports.findByIdForUpdate(reportId).orElseThrow(ReportQueryController::notFound);
        if (caller.getRole() != Role.CITIZEN || !report.getCitizen().getId().equals(caller.getId())) {
            throw forbidden("Only the citizen who filed this report can reopen it");
        }
        if (report.getStatus() != ReportStatus.RESOLVED) {
            throw new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, "Only RESOLVED reports can be reopened");
        }
        report.setStatus(ReportStatus.REOPENED);
        report.setResolvedAt(null);
        return view(reports.save(report));
    }

    private boolean visibleTo(User caller, Report report) {
        return switch (caller.getRole()) {
            case CITIZEN -> report.getCitizen().getId().equals(caller.getId());
            case OPERATIONS_MANAGER -> {
                CleaningTeam team = report.getLocation().getArea().getTeam();
                yield team.getOperationsManager() != null
                        && team.getOperationsManager().getId().equals(caller.getId());
            }
            case COMPANY_MANAGER -> caller.getCompany() != null
                    && report.getLocation().getArea().getCompany().getId().equals(caller.getCompany().getId());
            case TEAM_MEMBER -> caller.getTeam() != null
                    && assignments.findTopByReport_IdOrderByAssignedAtDesc(report.getId())
                    .filter(a -> a.getStatus() != AssignmentStatus.CANCELLED)
                    .map(a -> a.getTeam().getId().equals(caller.getTeam().getId()))
                    .orElse(false);
            case PLATFORM_ADMIN -> true;
        };
    }

    private ReportResponse view(Report r) {
        Location location = r.getLocation();
        Area area = location.getArea();
        List<CitizenSafeProofView> proofViews = proofs.findByReport_IdOrderBySubmittedAtAsc(r.getId()).stream()
                .map(p -> new CitizenSafeProofView(p.getId(), p.getPhotoUrl(), p.getCompletionNotes(),
                        p.getReviewStatus(), p.getReviewedAt()))
                .toList();
        return new ReportResponse(r.getId(), r.getStatus(),
                r.getCategory() == null ? null : r.getCategory().getName(),
                r.getSeverityScore(), r.getSeverityLevel(), r.getPriority(),
                r.getImage().getPhotoUrl(), r.getDescription(),
                new LocationView(area.getId(), area.getName(), location.getLatitude(),
                        location.getLongitude(), location.getAddressText()),
                proofViews, r.getCreatedAt(), r.getResolvedAt());
    }

    private User currentUser(Authentication authentication) {
        UUID id;
        try {
            id = UUID.fromString(authentication.getName());
        } catch (RuntimeException ex) {
            throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Invalid user identity");
        }
        return users.findById(id).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "User not found"));
    }

    private static ApiException notFound() {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Report not found");
    }

    private static ApiException forbidden(String detail) {
        return new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, detail);
    }

    public record ReportResponse(UUID id, ReportStatus status, String categoryName, BigDecimal severityScore,
                                 SeverityLevel severityLevel, Priority priority, String beforePhotoUrl, String description,
                                 LocationView location, List<CitizenSafeProofView> proofs, Instant createdAt, Instant resolvedAt) {}

    public record LocationView(UUID areaId, String areaName, Double latitude, Double longitude,
                               String addressText) {}

    public record CitizenSafeProofView(UUID id, String photoUrl, String completionNotes,
                                       ReviewStatus reviewStatus, Instant reviewedAt) {}
}
