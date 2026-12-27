
package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.dto.ReportResponse;
import com.cleanops.model.*;
import com.cleanops.repository.AssignmentRepository;
import com.cleanops.repository.ProofRepository;
import com.cleanops.repository.ReportRepository;
import com.cleanops.repository.UserRepository;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import com.cleanops.dto.NearbyReportView;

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
    private static final List<ReportStatus> OPEN_STATUSES = List.of(
            ReportStatus.SUBMITTED, ReportStatus.ANALYZED, ReportStatus.PENDING_AI,
            ReportStatus.ASSIGNED, ReportStatus.IN_PROGRESS, ReportStatus.PENDING_REVIEW,
            ReportStatus.REOPENED);

    @GetMapping("/nearby")
    @Transactional(readOnly = true)
    public List<NearbyReportView> nearby(Authentication authentication,
                                         @RequestParam double lat,
                                         @RequestParam double lng,
                                         @RequestParam(defaultValue = "50") double radiusMeters) {
        User caller = currentUser(authentication);
        Role role = caller.getRole();
        if (role != Role.CITIZEN && role != Role.OPERATIONS_MANAGER && role != Role.COMPANY_MANAGER) {
            throw forbidden("Your role cannot search nearby reports");
        }
        // Written as negated ranges so that NaN is rejected too.
        if (!(lat >= -90 && lat <= 90) || !(lng >= -180 && lng <= 180)
                || !(radiusMeters >= 10 && radiusMeters <= 500)) {
            throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                    "lat, lng or radiusMeters is out of range");
        }
        return reports.findByStatusInWithLocation(OPEN_STATUSES).stream()
                .filter(r -> r.getLocation() != null)
                .filter(r -> role == Role.CITIZEN || visibleTo(caller, r))
                .map(r -> nearbyView(r, lat, lng))
                .filter(v -> v.distanceMeters() <= radiusMeters)
                .sorted(Comparator.comparingDouble(NearbyReportView::distanceMeters))
                .limit(20)
                .toList();
    }

    private static NearbyReportView nearbyView(Report r, double lat, double lng) {
        Location location = r.getLocation();
        double latitude = location.getLatitude();
        double longitude = location.getLongitude();
        return new NearbyReportView(r.getId(), r.getStatus().name(),
                r.getCategory() == null ? null : r.getCategory().getName(),
                r.getSeverityLevel() == null ? null : r.getSeverityLevel().name(),
                distanceMeters(lat, lng, latitude, longitude), latitude, longitude,
                location.getAddressText(), r.getCreatedAt());
    }

    private static double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
        double p1 = Math.toRadians(lat1);
        double p2 = Math.toRadians(lat2);
        double dp = p2 - p1;
        double dl = Math.toRadians(lng2 - lng1);
        double h = Math.sin(dp / 2) * Math.sin(dp / 2)
                + Math.cos(p1) * Math.cos(p2) * Math.sin(dl / 2) * Math.sin(dl / 2);
        return 2 * 6371.0088 * 1000 * Math.asin(Math.sqrt(Math.min(1, h)));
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
        if (caller.getRole() != Role.CITIZEN || report.getCitizen() == null
                || !report.getCitizen().getId().equals(caller.getId())) {
            throw forbidden("Only the citizen who filed this report can reopen it");
        }
        if (report.getStatus() != ReportStatus.RESOLVED) {
            throw new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, "Only RESOLVED reports can be reopened");
        }
        Location loc = report.getLocation();
        Area area = loc == null ? null : loc.getArea();
        CleaningTeam team = area == null ? null : area.getTeam();
        Company company = area == null ? null : area.getCompany();
        if (area == null || !Boolean.TRUE.equals(area.getActive())
                || team == null || !Boolean.TRUE.equals(team.getActive())
                || company == null || !Boolean.TRUE.equals(company.getActive())) {
            throw new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT,
                    "This report's service area is currently inactive");
        }
        report.setStatus(ReportStatus.REOPENED);
        report.setResolvedAt(null);
        return view(reports.save(report));
    }

    private boolean visibleTo(User caller, Report report) {
        Location loc = report.getLocation();
        Area area = loc == null ? null : loc.getArea();
        return switch (caller.getRole()) {
            case CITIZEN -> report.getCitizen() != null && report.getCitizen().getId().equals(caller.getId());
            case OPERATIONS_MANAGER -> {
                CleaningTeam team = area == null ? null : area.getTeam();
                yield team != null && team.getOperationsManager() != null
                        && team.getOperationsManager().getId().equals(caller.getId());
            }
            case COMPANY_MANAGER -> caller.getCompany() != null && area != null && area.getCompany() != null
                    && area.getCompany().getId().equals(caller.getCompany().getId());
            case TEAM_MEMBER -> caller.getTeam() != null
                    && assignments.findTopByReport_IdOrderByAssignedAtDesc(report.getId())
                    .filter(a -> a.getStatus() != AssignmentStatus.CANCELLED)
                    .map(a -> a.getTeam() != null && a.getTeam().getId().equals(caller.getTeam().getId()))
                    .orElse(false);
            case PLATFORM_ADMIN -> true;
        };
    }

    private ReportResponse view(Report r) {
        Location location = r.getLocation();
        Area area = location == null ? null : location.getArea();
        List<ReportResponse.ProofResponse> proofViews = proofs.findByReport_IdOrderBySubmittedAtAsc(r.getId()).stream()
                .map(p -> new ReportResponse.ProofResponse(p.getId(), p.getPhotoUrl(), p.getCompletionNotes(),
                        p.getReviewStatus().name(), p.getReviewedAt()))
                .toList();
        return new ReportResponse(r.getId(), r.getStatus().name(),
                r.getCategory() == null ? null : r.getCategory().getName(),
                r.getSeverityScore(), r.getSeverityLevel() == null ? null : r.getSeverityLevel().name(),
                r.getPriority() == null ? null : r.getPriority().name(),
                r.getImage() == null ? null : r.getImage().getPhotoUrl(), r.getDescription(),
                location == null || area == null ? null
                        : new ReportResponse.LocationView(area.getId(), area.getName(), location.getLatitude(),
                        location.getLongitude(), location.getAddressText(), area.getZoneCode()),
                proofViews, r.getCreatedAt(), r.getResolvedAt());
    }

    private User currentUser(Authentication authentication) {
        UUID id;
        try {
            id = UUID.fromString(authentication.getName());
        } catch (RuntimeException ex) {
            throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Invalid user identity");
        }
        User user = users.findById(id).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "User not found"));
        if (user.getAccountStatus() != AccountStatus.ACTIVE) {
            throw forbidden("Active account required");
        }
        return user;
    }

    private static ApiException notFound() {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Report not found");
    }

    private static ApiException forbidden(String detail) {
        return new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, detail);
    }

}
