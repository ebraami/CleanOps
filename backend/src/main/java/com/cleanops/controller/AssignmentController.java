package com.cleanops.controller;

import com.cleanops.ai.AiVerifyCleanupClient;
import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.net.URI;
import java.time.Instant;
import java.util.*;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
public class AssignmentController {
    private static final List<AssignmentStatus> ACTIVE_ASSIGNMENTS = List.of(
            AssignmentStatus.ASSIGNED, AssignmentStatus.IN_PROGRESS, AssignmentStatus.PENDING_REVIEW);
    private final AssignmentRepository assignments;
    private final ProofRepository proofs;
    private final ReportRepository reports;
    private final UserRepository users;
    private final CleaningTeamRepository teams;
    private final AreaRepository areas;
    private final AiVerifyCleanupClient verifyCleanupClient;
    private final TransactionTemplate txTemplate;
    @Value("${supabase.url:}") private String supabaseUrl;
    @Value("${supabase.storage-bucket:cleanops-media}") private String storageBucket;

    public AssignmentController(AssignmentRepository assignments, ProofRepository proofs,
                                ReportRepository reports, UserRepository users, CleaningTeamRepository teams, AreaRepository areas,
                                AiVerifyCleanupClient verifyCleanupClient) {
        this(assignments, proofs, reports, users, teams, areas, verifyCleanupClient, null);
    }

    @Autowired
    public AssignmentController(AssignmentRepository assignments, ProofRepository proofs,
                                ReportRepository reports, UserRepository users, CleaningTeamRepository teams, AreaRepository areas,
                                AiVerifyCleanupClient verifyCleanupClient, PlatformTransactionManager txManager) {
        this.assignments = assignments; this.proofs = proofs; this.reports = reports;
        this.users = users; this.teams = teams; this.areas = areas;
        this.verifyCleanupClient = verifyCleanupClient;
        this.txTemplate = txManager == null ? null : new TransactionTemplate(txManager);
    }

    @PostMapping("/assignments")
    @Transactional
    public ResponseEntity<AssignmentView> dispatch(Authentication auth, @Valid @RequestBody DispatchRequest body) {
        User manager = current(auth);
        requireRole(manager, Role.OPERATIONS_MANAGER);
        CleaningTeam team = pairedTeam(manager)
                .orElseThrow(() -> forbidden("Operations Manager has no active paired team"));
        if (body.teamId() != null && !body.teamId().equals(team.getId())) throw forbidden("Dispatch team does not match your paired team");
        Report report = reports.findByIdForUpdate(body.reportId()).orElseThrow(() -> notFound("Report not found"));
        Location loc = report.getLocation();
        Area area = loc == null ? null : loc.getArea();
        if (area == null || !Boolean.TRUE.equals(area.getActive()) || area.getTeam() == null
                || !area.getTeam().getId().equals(team.getId()))
            throw forbidden("Report is outside your active paired area");
        if (area.getCompany() != null && Boolean.FALSE.equals(area.getCompany().getActive()))
            throw forbidden("Company account is deactivated");
        if (!List.of(ReportStatus.ANALYZED, ReportStatus.PENDING_AI, ReportStatus.REOPENED).contains(report.getStatus()))
            throw conflict("Only ANALYZED, PENDING_AI, or REOPENED reports can be dispatched");
        if (assignments.existsByReport_IdAndStatusIn(report.getId(), ACTIVE_ASSIGNMENTS))
            throw conflict("This report already has an active assignment");
        Assignment assignment = new Assignment();
        assignment.setReport(report); assignment.setTeam(team); assignment.setOperationsManager(manager);
        assignment.setInstructions(trimToNull(body.instructions())); assignment.setStatus(AssignmentStatus.ASSIGNED);
        report.setStatus(ReportStatus.ASSIGNED);
        return ResponseEntity.status(HttpStatus.CREATED).body(view(assignments.save(assignment)));
    }

    @GetMapping("/assignments")
    @Transactional(readOnly = true)
    public List<AssignmentView> list(Authentication auth, @RequestParam(required = false) AssignmentStatus status) {
        User caller = current(auth);
        requireActiveAccount(caller);
        List<Assignment> source = switch (caller.getRole()) {
            case OPERATIONS_MANAGER -> pairedTeam(caller).map(team -> assignments.findByTeam_IdOrderByAssignedAtDesc(team.getId()).stream()
                    .filter(a -> a.getOperationsManager() != null && a.getOperationsManager().getId().equals(caller.getId())).toList()).orElse(List.of());
            case TEAM_MEMBER -> caller.getTeam() == null ? List.of() : assignments.findByTeam_IdOrderByAssignedAtDesc(caller.getTeam().getId());
            case COMPANY_MANAGER -> caller.getCompany() == null ? List.of() : assignments.findByTeam_Company_IdOrderByAssignedAtDesc(caller.getCompany().getId());
            default -> throw forbidden("Role cannot view assignments");
        };
        return source.stream().filter(a -> status == null || status == a.getStatus())
                .sorted(Comparator.comparing(Assignment::getAssignedAt).reversed()).map(this::view).toList();
    }

    @GetMapping("/assignments/{assignmentId}")
    @Transactional(readOnly = true)
    public AssignmentView get(Authentication auth, @PathVariable UUID assignmentId) {
        User caller = current(auth);
        requireActiveAccount(caller);
        Assignment assignment = assignments.findById(assignmentId).orElseThrow(() -> notFound("Assignment not found"));
        boolean visible = switch (caller.getRole()) {
            case OPERATIONS_MANAGER -> pairedTeam(caller).map(team -> assignment.getOperationsManager() != null
                    && assignment.getOperationsManager().getId().equals(caller.getId())
                    && assignment.getTeam().getId().equals(team.getId())).orElse(false);
            case TEAM_MEMBER -> caller.getTeam() != null && assignment.getTeam().getId().equals(caller.getTeam().getId());
            case COMPANY_MANAGER -> caller.getCompany() != null && assignment.getTeam().getCompany() != null
                    && assignment.getTeam().getCompany().getId().equals(caller.getCompany().getId());
            default -> false;
        };
        if (!visible) throw forbidden("Assignment is outside your team");
        return view(assignment);
    }

    @PostMapping("/assignments/{assignmentId}/start")
    @Transactional
    public AssignmentView start(Authentication auth, @PathVariable UUID assignmentId) {
        User member = current(auth); requireRole(member, Role.TEAM_MEMBER);
        // Lock Report -> Assignment to match cancel/dispatch lock order (prevents AB-BA deadlocks).
        Assignment initial = assignments.findById(assignmentId).orElseThrow(() -> notFound("Assignment not found"));
        reports.findByIdForUpdate(initial.getReport().getId()).orElseThrow(() -> notFound("Report not found"));
        Assignment a = assignments.findByIdForUpdate(assignmentId).orElseThrow(() -> notFound("Assignment not found"));
        requireTeam(member, a);
        if (a.getStatus() != AssignmentStatus.ASSIGNED) throw conflict("Only ASSIGNED work can be started");
        Instant now = Instant.now(); a.setStatus(AssignmentStatus.IN_PROGRESS); a.setStartedAt(now);
        a.getReport().setStatus(ReportStatus.IN_PROGRESS);
        return view(assignments.save(a));
    }

    @PostMapping("/assignments/{assignmentId}/cancel")
    @Transactional
    public AssignmentView cancel(Authentication auth, @PathVariable UUID assignmentId) {
        User manager = current(auth); requireRole(manager, Role.OPERATIONS_MANAGER);
        // Read report id first, then lock Report -> Assignment to match dispatch/reopen lock order (no deadlock).
        Assignment initial = assignments.findById(assignmentId).orElse(null);
        Report lockedReport = null;
        if (initial != null && initial.getReport() != null) {
            lockedReport = reports.findByIdForUpdate(initial.getReport().getId()).orElse(null);
        }
        Assignment a = assignments.findByIdForUpdate(assignmentId).orElseThrow(() -> notFound("Assignment not found"));
        Report report = lockedReport != null ? lockedReport
                : reports.findByIdForUpdate(a.getReport().getId()).orElseThrow(() -> notFound("Report not found"));
        boolean ownsByTeam = pairedTeam(manager)
                .map(t -> a.getTeam() != null && t.getId().equals(a.getTeam().getId()))
                .orElse(false);
        boolean ownsByLegacyRef = a.getOperationsManager() != null
                && a.getOperationsManager().getId().equals(manager.getId())
                && pairedTeam(manager).isEmpty();
        if (!ownsByTeam && (teams.findAll().stream().anyMatch(t -> Boolean.TRUE.equals(t.getActive())
                && a.getTeam() != null && t.getId().equals(a.getTeam().getId())) || !ownsByLegacyRef)) {
            if (!ownsByTeam && !ownsByLegacyRef) {
                throw forbidden("Assignment is outside your team");
            }
            if (!ownsByTeam) {
                throw forbidden("Assignment is outside your active paired team");
            }
        }
        if (a.getStatus() != AssignmentStatus.ASSIGNED && a.getStatus() != AssignmentStatus.IN_PROGRESS)
            throw conflict("Only ASSIGNED or IN_PROGRESS assignments can be cancelled");
        a.setStatus(AssignmentStatus.CANCELLED);
        boolean fullyAnalyzed = report.getCategory() != null
                && report.getSeverityScore() != null
                && report.getSeverityLevel() != null
                && report.getPriority() != null;
        if (fullyAnalyzed) {
            report.setStatus(ReportStatus.ANALYZED);
        } else {
            // chk_reports_pending_ai_nullable requires all four AI fields to be null in PENDING_AI.
            report.setCategory(null);
            report.setSeverityScore(null);
            report.setSeverityLevel(null);
            report.setPriority(null);
            report.setStatus(ReportStatus.PENDING_AI);
        }
        Assignment saved = assignments.save(a);
        Set<UUID> previouslyCancelled = new HashSet<>();
        previouslyCancelled.add(a.getTeam().getId());
        assignments.findByReport_IdAndStatus(report.getId(), AssignmentStatus.CANCELLED)
                .forEach(cancelled -> previouslyCancelled.add(cancelled.getTeam().getId()));
        Optional<Area> backup = areas.findAll().stream()
                .filter(x -> Boolean.TRUE.equals(x.getActive())
                        && x.getTeam() != null
                        && Boolean.TRUE.equals(x.getTeam().getActive())
                        && (x.getTeam().getOperationsManager() == null
                            || x.getTeam().getOperationsManager().getAccountStatus() == AccountStatus.ACTIVE))
                .filter(x -> !previouslyCancelled.contains(x.getTeam().getId()))
                .filter(x -> x.getCompany() != null && Boolean.TRUE.equals(x.getCompany().getActive()))
                .filter(x -> within(x, report.getLocation().getLatitude(), report.getLocation().getLongitude()))
                .min(Comparator.comparingDouble((Area x) -> roundedDistanceKm(report.getLocation().getLatitude(), report.getLocation().getLongitude(), x.getCenterLatitude(), x.getCenterLongitude()))
                        .thenComparing(Area::getZoneCode, Comparator.nullsLast(Comparator.reverseOrder()))
                        .thenComparing(Area::getId));
        if (backup.isEmpty()) throw conflict("No second active Team covers this location");
        report.getLocation().setArea(backup.get());
        return view(saved);
    }

    @PostMapping("/assignments/{assignmentId}/proofs")
    public ResponseEntity<ProofView> submitProof(Authentication auth, @PathVariable UUID assignmentId,
                                                 @Valid @RequestBody SubmitProofRequest body) {
        record SavedProofCtx(Proof proof, String beforeUrl) {}
        SavedProofCtx ctx = txRun(() -> {
            User member = current(auth); requireRole(member, Role.TEAM_MEMBER);
            // Lock Report -> Assignment to match cancel/dispatch lock order.
            Assignment initial = assignments.findById(assignmentId).orElseThrow(() -> notFound("Assignment not found"));
            reports.findByIdForUpdate(initial.getReport().getId()).orElseThrow(() -> notFound("Report not found"));
            Assignment a = assignments.findByIdForUpdate(assignmentId).orElseThrow(() -> notFound("Assignment not found"));
            requireTeam(member, a);
            if (a.getStatus() != AssignmentStatus.IN_PROGRESS) throw conflict("Proofs can only be submitted for IN_PROGRESS assignments");
            if (proofs.existsByAssignment_IdAndReviewStatus(a.getId(), ReviewStatus.PENDING)) throw conflict("A proof is already awaiting review");
            if (!validSupabaseUrl(body.photoUrl(), a.getId())) throw badRequest("photoUrl must be a scoped HTTPS Supabase Storage object URL for this assignment");
            Proof proof = new Proof(); proof.setAssignment(a); proof.setReport(a.getReport()); proof.setSubmittedBy(member);
            proof.setPhotoUrl(body.photoUrl().trim()); proof.setCompletionNotes(trimToNull(body.completionNotes()));
            proof.setReviewStatus(ReviewStatus.PENDING); a.setStatus(AssignmentStatus.PENDING_REVIEW);
            a.getReport().setStatus(ReportStatus.PENDING_REVIEW);
            Proof persisted = proofs.save(proof); assignments.save(a);
            String before = a.getReport().getImage() == null ? null : a.getReport().getImage().getPhotoUrl();
            return new SavedProofCtx(persisted, before);
        });
        Proof saved = ctx.proof();
        // Run AI audit OUTSIDE database transaction/row-lock so slow AI never stalls DB connections or rolls back proofs.
        Optional<AiVerifyCleanupClient.Verdict> verdict = Optional.empty();
        try {
            verdict = verifyCleanupClient.verify(ctx.beforeUrl(), saved.getPhotoUrl());
        } catch (RuntimeException ex) {
            verdict = Optional.empty();
        }
        if (verdict.isPresent()) {
            final AiVerifyCleanupClient.Verdict v = verdict.get();
            final UUID proofId = saved.getId();
            saved = txRun(() -> {
                Proof target = proofId == null ? ctx.proof() : proofs.findById(proofId).orElse(ctx.proof());
                target.setAiCleared(v.cleared());
                target.setAiDuplicateSuspect(v.duplicateSuspect());
                target.setAiAfterScore(v.afterScore());
                target.setAiAuditSummary(v.auditSummary());
                target.setAiBlurWarning(v.blurWarning());
                return proofs.save(target);
            });
        }
        return ResponseEntity.status(HttpStatus.CREATED).body(proofView(saved));
    }

    private <T> T txRun(java.util.function.Supplier<T> fn) {
        return txTemplate != null ? txTemplate.execute(s -> fn.get()) : fn.get();
    }

    @PostMapping("/proofs/{proofId}/review")
    @Transactional
    public ProofView review(Authentication auth, @PathVariable UUID proofId, @Valid @RequestBody ReviewProofRequest body) {
        User manager = current(auth); requireRole(manager, Role.OPERATIONS_MANAGER);
        Proof proof = proofs.findById(proofId).orElseThrow(() -> notFound("Proof not found"));
        // Lock Report -> Assignment to match cancel/dispatch lock order.
        Assignment initial = proof.getAssignment();
        reports.findByIdForUpdate(initial.getReport().getId()).orElseThrow(() -> notFound("Report not found"));
        Assignment a = assignments.findByIdForUpdate(initial.getId()).orElseThrow(() -> notFound("Assignment not found"));
        boolean liveOwner = pairedTeam(manager)
                .map(t -> a.getTeam() != null && t.getId().equals(a.getTeam().getId()))
                .orElse(false);
        if (!liveOwner) throw forbidden("Proof is outside your active paired team");
        if (proof.getReviewStatus() != ReviewStatus.PENDING || a.getStatus() != AssignmentStatus.PENDING_REVIEW)
            throw conflict("Only pending proofs can be reviewed");
        boolean approved = body.isApproved();
        if (body.decision() == null && body.approved() == null) throw badRequest("decision is required");
        if (body.decision() != null && !body.decision().equals("APPROVED") && !body.decision().equals("REJECTED")) throw badRequest("decision must be APPROVED or REJECTED");
        if (Boolean.TRUE.equals(body.approved()) && "REJECTED".equals(body.decision()) || Boolean.FALSE.equals(body.approved()) && "APPROVED".equals(body.decision())) throw badRequest("decision conflicts with approved");
        if (approved) {
            proof.setReviewStatus(ReviewStatus.APPROVED); a.setStatus(AssignmentStatus.COMPLETED);
            a.setCompletedAt(Instant.now()); a.getReport().setStatus(ReportStatus.RESOLVED); a.getReport().setResolvedAt(Instant.now());
        } else {
            if (body.reviewNotes() == null || body.reviewNotes().isBlank()) throw badRequest("reviewNotes is required when rejecting proof");
            proof.setReviewStatus(ReviewStatus.REJECTED); a.setStatus(AssignmentStatus.IN_PROGRESS);
            a.getReport().setStatus(ReportStatus.IN_PROGRESS); a.getReport().setResolvedAt(null);
        }
        proof.setReviewedBy(manager); proof.setReviewedAt(Instant.now()); proof.setReviewNotes(trimToNull(body.reviewNotes()));
        assignments.save(a);
        return proofView(proofs.save(proof));
    }

    private AssignmentView view(Assignment a) {
        Report r = a.getReport(); Location l = r.getLocation(); Area area = l.getArea();
        List<ProofView> proofViews = proofs.findByAssignment_IdOrderBySubmittedAtDesc(a.getId()).stream().map(AssignmentController::proofView).toList();
        ProofView latestProof = proofViews.isEmpty() ? null : proofViews.get(0);
        return new AssignmentView(a.getId(), a.getTeam().getId(), a.getTeam().getName(), a.getStatus(), a.getInstructions(), a.getAssignedAt(), a.getStartedAt(), a.getCompletedAt(),
                new ReportView(r.getId(), r.getStatus(), r.getImage().getPhotoUrl(), l.getAddressText(), area.getName(), l.getLatitude(), l.getLongitude(),
                        r.getCategory() == null ? null : r.getCategory().getName(), r.getCategory() == null ? null : r.getCategory().getName(),
                        r.getSeverityLevel(), r.getSeverityScore(), r.getPriority(), r.getDescription(), r.getCreatedAt(), new LocationView(area.getId(), area.getName(),
                        l.getLatitude(), l.getLongitude(), l.getAddressText())),
                new TeamView(a.getTeam().getId(), a.getTeam().getName(), Boolean.TRUE.equals(a.getTeam().getActive())),
                new UserView(a.getOperationsManager().getId(), a.getOperationsManager().getFullName()), latestProof, proofViews);
    }
    private static ProofView proofView(Proof p) {
        UserView submittedBy = p.getSubmittedBy() == null ? null : new UserView(p.getSubmittedBy().getId(), p.getSubmittedBy().getFullName());
        return new ProofView(p.getId(), p.getPhotoUrl(), p.getCompletionNotes(), p.getReviewStatus(), p.getReviewNotes(), p.getSubmittedAt(), p.getReviewedAt(), submittedBy, p.getAiCleared(), p.getAiDuplicateSuspect(), p.getAiAfterScore(), p.getAiAuditSummary(), p.getAiBlurWarning());
    }
    private boolean validSupabaseUrl(String value, UUID assignmentId) {
        try {
            String base = supabaseUrl == null ? "" : supabaseUrl.trim().replaceAll("/+$", "");
            if (base.isEmpty()) {
                return false;
            }
            URI u = URI.create(value.trim());
            URI configured = URI.create(base + "/storage/v1/object/public/" + storageBucket + "/");
            String rawPath = u.getRawPath();
            if (!"https".equalsIgnoreCase(u.getScheme())
                    || !"https".equalsIgnoreCase(configured.getScheme())
                    || u.getHost() == null
                    || u.getUserInfo() != null
                    || !Objects.equals(u.getHost(), configured.getHost())
                    || u.getPort() != configured.getPort()
                    || rawPath == null
                    || rawPath.indexOf('%') >= 0
                    || rawPath.indexOf('\\') >= 0
                    || u.getRawQuery() != null
                    || u.getRawFragment() != null) {
                return false;
            }
            String normalizedPath = u.normalize().getRawPath();
            String expectedPrefix = configured.getRawPath() + "cleanops/proofs/" + assignmentId + "/";
            return normalizedPath != null
                    && normalizedPath.startsWith(expectedPrefix)
                    && normalizedPath.length() > expectedPrefix.length();
        } catch (RuntimeException ex) {
            return false;
        }
    }
    private static double roundedDistanceKm(double lat1, double lon1, double lat2, double lon2) {
        return Math.round(distanceKm(lat1, lon1, lat2, lon2) * 10_000d) / 10_000d;
    }
    private static boolean within(Area area, double lat, double lon) { return distanceKm(area.getCenterLatitude(), area.getCenterLongitude(), lat, lon) <= area.getCoverageRadiusKm().doubleValue(); }
    private static double distanceKm(double lat1, double lon1, double lat2, double lon2) {
        double dLat=Math.toRadians(lat2-lat1), dLon=Math.toRadians(lon2-lon1);
        double h=Math.sin(dLat/2)*Math.sin(dLat/2)+Math.cos(Math.toRadians(lat1))*Math.cos(Math.toRadians(lat2))*Math.sin(dLon/2)*Math.sin(dLon/2);
        return 6371.0088*2*Math.atan2(Math.sqrt(h),Math.sqrt(1-h));
    }
    private static void requireTeam(User u, Assignment a) {
        if (u.getTeam() == null || a.getTeam() == null || !a.getTeam().getId().equals(u.getTeam().getId())) {
            throw forbidden("Assignment is outside your team");
        }
        if (Boolean.FALSE.equals(a.getTeam().getActive())) {
            throw forbidden("Your team is currently inactive");
        }
        if (a.getTeam().getCompany() != null && Boolean.FALSE.equals(a.getTeam().getCompany().getActive())) {
            throw forbidden("Your company account has been deactivated");
        }
    }
    private Optional<CleaningTeam> pairedTeam(User manager) {
        return teams.findAll().stream()
                .filter(team -> Boolean.TRUE.equals(team.getActive()))
                .filter(team -> team.getCompany() == null || Boolean.TRUE.equals(team.getCompany().getActive()))
                .filter(team -> team.getOperationsManager() != null
                        && manager.getId().equals(team.getOperationsManager().getId()))
                .findFirst();
    }
    private static void requireActiveAccount(User user) {
        if (user.getAccountStatus() != AccountStatus.ACTIVE) throw forbidden("Active account required");
    }
    private User current(Authentication auth) { UUID id; try { id=UUID.fromString(auth.getName()); } catch(RuntimeException e) { throw new ApiException("UNAUTHORIZED",HttpStatus.UNAUTHORIZED,"Invalid user identity"); } return users.findById(id).orElseThrow(()->notFound("User not found")); }
    private static void requireRole(User u, Role role) { if (u.getRole()!=role || u.getAccountStatus()!=AccountStatus.ACTIVE) throw forbidden("Active " + role + " role required"); }
    private static String trimToNull(String s) { return s == null || s.isBlank() ? null : s.trim(); }
    private static ApiException forbidden(String d) { return new ApiException("FORBIDDEN",HttpStatus.FORBIDDEN,d); }
    private static ApiException badRequest(String d) { return new ApiException("VALIDATION_ERROR",HttpStatus.BAD_REQUEST,d); }
    private static ApiException conflict(String d) { return new ApiException("STATE_CONFLICT",HttpStatus.CONFLICT,d); }
    private static ApiException notFound(String d) { return new ApiException("NOT_FOUND",HttpStatus.NOT_FOUND,d); }

    public record DispatchRequest(@NotNull UUID reportId, @Size(max=2000) String instructions, UUID teamId) {}
    public record SubmitProofRequest(@NotBlank String photoUrl, @Size(max=5000) String completionNotes) {}
    public record ReviewProofRequest(@jakarta.validation.constraints.Pattern(regexp="APPROVED|REJECTED") String decision, Boolean approved, @Size(max=5000) String reviewNotes) {
        public boolean isApproved() { return decision != null ? "APPROVED".equals(decision) : Boolean.TRUE.equals(approved); }
    }
    public record AssignmentView(UUID id, UUID teamId, String teamName, AssignmentStatus status, String instructions, Instant assignedAt, Instant startedAt, Instant completedAt, ReportView report, TeamView team, UserView operationsManager, ProofView proof, List<ProofView> proofs) {}
    public record ReportView(UUID id, ReportStatus status, String beforePhotoUrl, String addressText, String areaName, Double latitude, Double longitude, String category, String categoryName, SeverityLevel severityLevel, BigDecimal severityScore, Priority priority, String description, Instant createdAt, LocationView location) {}
    public record LocationView(UUID areaId, String areaName, Double latitude, Double longitude, String addressText) {}
    public record TeamView(UUID id, String name, Boolean active) {}
    public record UserView(UUID id, String fullName) {}
    public record ProofView(UUID id, String photoUrl, String completionNotes, ReviewStatus reviewStatus, String reviewNotes, Instant submittedAt, Instant reviewedAt, UserView submittedBy, Boolean aiCleared, Boolean aiDuplicateSuspect, BigDecimal aiAfterScore, String aiAuditSummary, Boolean aiBlurWarning) {}
}
