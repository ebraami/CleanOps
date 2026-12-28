package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.Objects;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/tickets")
public class TicketController {
    private final TicketRepository tickets;
    private final UserRepository users;
    private final ReportRepository reports;
    private final AssignmentRepository assignments;
    private final AreaRepository areas;

    public TicketController(TicketRepository tickets, UserRepository users, ReportRepository reports,
            AssignmentRepository assignments, AreaRepository areas) {
        this.tickets = tickets;
        this.users = users;
        this.reports = reports;
        this.assignments = assignments;
        this.areas = areas;
    }

    @PostMapping
    @Transactional
    public ResponseEntity<TicketView> create(Authentication authentication, @Valid @RequestBody CreateTicketRequest body) {
        User creator = currentUser(authentication);
        Ticket ticket = new Ticket();
        ticket.setCreatedBy(creator);
        ticket.setTicketType(body.ticketType());
        ticket.setSubject(body.subject().trim());
        ticket.setDescription(body.description().trim());
        ticket.setStatus(TicketStatus.OPEN);
        if (body.ticketType() == TicketType.GENERAL_APP_FEEDBACK) {
            if (body.reportId() != null) throw badRequest("GENERAL_APP_FEEDBACK cannot reference a report");
        } else {
            if (body.reportId() == null) throw badRequest("REPORT_ISSUE requires reportId");
            Report report = reports.findById(body.reportId()).orElseThrow(() ->
                    new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Report not found"));
            if (!mayReportIssue(creator, report)) {
                throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN,
                        "Only the report citizen or an active member of its assigned team may create this ticket");
            }
            ticket.setReport(report);
        }
        return ResponseEntity.status(HttpStatus.CREATED).body(view(tickets.save(ticket)));
    }

    @GetMapping
    @Transactional(readOnly = true)
    public List<TicketView> list(Authentication authentication,
            @RequestParam(required = false) TicketStatus status,
            @RequestParam(required = false) TicketType ticketType) {
        User caller = currentUser(authentication);
        java.util.Set<UUID> opsAreaIds = caller.getRole() == Role.OPERATIONS_MANAGER
                ? areas.findAll().stream()
                        .filter(area -> Boolean.TRUE.equals(area.getActive())
                                && area.getTeam() != null
                                && Boolean.TRUE.equals(area.getTeam().getActive())
                                && (area.getCompany() == null || Boolean.TRUE.equals(area.getCompany().getActive()))
                                && area.getTeam().getOperationsManager() != null
                                && caller.getId().equals(area.getTeam().getOperationsManager().getId()))
                        .map(Area::getId)
                        .collect(java.util.stream.Collectors.toSet())
                : java.util.Set.of();
        return tickets.findAll().stream()
                .filter(ticket -> visibleTo(caller, ticket, opsAreaIds))
                .filter(ticket -> status == null || ticket.getStatus() == status)
                .filter(ticket -> ticketType == null || ticket.getTicketType() == ticketType)
                .sorted((a,b) -> b.getCreatedAt().compareTo(a.getCreatedAt()))
                .map(TicketController::view).toList();
    }

    @PatchMapping("/{ticketId}")
    @Transactional
    public TicketView update(Authentication authentication, @PathVariable UUID ticketId,
            @Valid @RequestBody UpdateTicketRequest body) {
        Ticket ticket = creatorTicket(authentication, ticketId);
        if (ticket.getStatus() != TicketStatus.OPEN) throw stateConflict("Only OPEN tickets can be edited");
        ticket.setSubject(body.subject().trim());
        ticket.setDescription(body.description().trim());
        return view(tickets.save(ticket));
    }

    @DeleteMapping("/{ticketId}")
    @Transactional
    public TicketView cancel(Authentication authentication, @PathVariable UUID ticketId) {
        Ticket ticket = creatorTicket(authentication, ticketId);
        if (ticket.getStatus() != TicketStatus.OPEN) throw stateConflict("Only OPEN tickets can be cancelled");
        ticket.setStatus(TicketStatus.CANCELLED);
        return view(tickets.save(ticket));
    }

    @PostMapping("/{ticketId}/confirm")
    @Transactional
    public TicketView confirm(Authentication authentication, @PathVariable UUID ticketId,
            @Valid @RequestBody ConfirmResolutionRequest body) {
        Ticket ticket = creatorTicket(authentication, ticketId);
        if (ticket.getStatus() != TicketStatus.RESOLVED) throw stateConflict("Only RESOLVED tickets can be confirmed");
        if (Boolean.TRUE.equals(body.confirmed())) {
            ticket.setStatus(TicketStatus.CLOSED);
        } else {
            boolean resolvedByCompanyManager = ticket.getReviewedBy() != null
                    && ticket.getReviewedBy().getRole() == Role.COMPANY_MANAGER;
            ticket.setStatus(resolvedByCompanyManager ? TicketStatus.ESCALATED : TicketStatus.IN_REVIEW);
            ticket.setResolvedAt(null);
            ticket.setResolutionNote(null);
        }
        return view(tickets.save(ticket));
    }

    @PostMapping("/{ticketId}/claim")
    @Transactional
    public TicketView claim(Authentication authentication, @PathVariable UUID ticketId) {
        User caller = currentUser(authentication);
        Ticket ticket = tickets.findByIdForUpdate(ticketId).orElseThrow(() -> new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Ticket not found"));
        if (ticket.getTicketType() == TicketType.REPORT_ISSUE) {
            if (!isOpsManagerForTicket(caller, ticket))
                throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Only the area's Operations Manager may claim this ticket");
        } else if (caller.getRole() != Role.PLATFORM_ADMIN) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Only Platform Admin may claim app feedback");
        }
        if (ticket.getStatus() != TicketStatus.OPEN) throw stateConflict("Only OPEN tickets can be claimed");
        ticket.setStatus(TicketStatus.IN_REVIEW); ticket.setReviewedBy(caller);
        return view(tickets.save(ticket));
    }

    @PostMapping("/{ticketId}/escalate")
    @Transactional
    public TicketView escalate(Authentication authentication, @PathVariable UUID ticketId) {
        User caller = currentUser(authentication);
        Ticket ticket = tickets.findByIdForUpdate(ticketId).orElseThrow(() -> new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Ticket not found"));
        if (ticket.getTicketType() != TicketType.REPORT_ISSUE) throw badRequest("Only REPORT_ISSUE tickets can be escalated");
        requireOpsForArea(caller, ticket);
        if (ticket.getStatus() != TicketStatus.IN_REVIEW) throw stateConflict("Only IN_REVIEW tickets can be escalated");
        ticket.setStatus(TicketStatus.ESCALATED);
        return view(tickets.save(ticket));
    }

    @PostMapping("/{ticketId}/resolve")
    @Transactional
    public TicketView resolve(Authentication authentication, @PathVariable UUID ticketId,
            @Valid @RequestBody ResolveTicketRequest body) {
        User caller = currentUser(authentication);
        Ticket ticket = tickets.findByIdForUpdate(ticketId).orElseThrow(() -> new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Ticket not found"));
        if (body.resolutionNote() == null || body.resolutionNote().isBlank()) throw badRequest("resolutionNote is required");
        if (ticket.getTicketType() == TicketType.GENERAL_APP_FEEDBACK) {
            if (caller.getRole() != Role.PLATFORM_ADMIN)
                throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Only Platform Admin may resolve feedback");
            if (ticket.getStatus() != TicketStatus.IN_REVIEW) throw stateConflict("Only IN_REVIEW feedback can be resolved");
        } else if (caller.getRole() == Role.OPERATIONS_MANAGER) {
            requireOpsForArea(caller, ticket);
            if (ticket.getStatus() != TicketStatus.IN_REVIEW) throw stateConflict("Operations can resolve only IN_REVIEW tickets");
        } else if (caller.getRole() == Role.COMPANY_MANAGER) {
            if (!isCompanyManagerForTicket(caller, ticket))
                throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Ticket is outside your company");
            if (ticket.getStatus() != TicketStatus.ESCALATED) throw stateConflict("Company Managers can resolve only ESCALATED tickets");
        } else throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Role cannot resolve this ticket");
        ticket.setStatus(TicketStatus.RESOLVED); ticket.setResolutionNote(body.resolutionNote().trim());
        ticket.setResolvedAt(Instant.now()); ticket.setReviewedBy(caller);
        return view(tickets.save(ticket));
    }

    private static void requireOpsForArea(User caller, Ticket ticket) {
        if (!isOpsManagerForTicket(caller, ticket))
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Ticket is outside your area");
    }

    private static boolean isOpsManagerForTicket(User caller, Ticket ticket) {
        if (caller.getRole() != Role.OPERATIONS_MANAGER || ticket.getReport() == null) {
            return false;
        }
        Location location = ticket.getReport().getLocation();
        Area area = location == null ? null : location.getArea();
        CleaningTeam team = area == null ? null : area.getTeam();
        User opsManager = team == null ? null : team.getOperationsManager();
        if (area != null && Boolean.FALSE.equals(area.getActive())) return false;
        if (team != null && Boolean.FALSE.equals(team.getActive())) return false;
        if (area != null && area.getCompany() != null && Boolean.FALSE.equals(area.getCompany().getActive())) return false;
        return opsManager != null && caller.getId().equals(opsManager.getId());
    }

    private static boolean isCompanyManagerForTicket(User caller, Ticket ticket) {
        if (caller.getCompany() == null || ticket.getReport() == null) {
            return false;
        }
        Location location = ticket.getReport().getLocation();
        Area area = location == null ? null : location.getArea();
        Company company = area == null ? null : area.getCompany();
        if (company != null && Boolean.FALSE.equals(company.getActive())) return false;
        return company != null && caller.getCompany().getId().equals(company.getId());
    }

    private Ticket creatorTicket(Authentication auth, UUID id) {
        User caller = currentUser(auth);
        UUID userId = caller.getId();
        Ticket ticket = tickets.findByIdForUpdate(id)
                .or(() -> tickets.findById(id))
                .orElseThrow(() -> new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Ticket not found"));
        if (!ticket.getCreatedBy().getId().equals(userId)) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Only the ticket creator may perform this action");
        }
        return ticket;
    }

    private boolean mayReportIssue(User creator, Report report) {
        if (report.getCitizen().getId().equals(creator.getId())) return true;
        if (creator.getRole() != Role.TEAM_MEMBER || creator.getAccountStatus() != AccountStatus.ACTIVE
                || creator.getTeam() == null || !Boolean.TRUE.equals(creator.getTeam().getActive())) return false;
        return assignments.findTopByReport_IdOrderByAssignedAtDesc(report.getId())
                .filter(a -> a.getStatus() != AssignmentStatus.CANCELLED)
                .map(a -> a.getTeam().getId().equals(creator.getTeam().getId())
                        && Boolean.TRUE.equals(a.getTeam().getActive()))
                .orElse(false);
    }

    private boolean visibleTo(User caller, Ticket ticket, java.util.Set<UUID> opsAreaIds) {
        return switch (caller.getRole()) {
            case CITIZEN, TEAM_MEMBER -> ticket.getCreatedBy().getId().equals(caller.getId());
            case OPERATIONS_MANAGER -> {
                if (ticket.getTicketType() != TicketType.REPORT_ISSUE
                        || ticket.getReport() == null
                        || ticket.getReport().getLocation() == null
                        || ticket.getReport().getLocation().getArea() == null) {
                    yield false;
                }
                yield opsAreaIds.contains(ticket.getReport().getLocation().getArea().getId());
            }
            case COMPANY_MANAGER -> ticket.getTicketType() == TicketType.REPORT_ISSUE
                    && (ticket.getStatus() == TicketStatus.ESCALATED
                        || ticket.getStatus() == TicketStatus.RESOLVED
                        || ticket.getStatus() == TicketStatus.CLOSED)
                    && isCompanyManagerForTicket(caller, ticket);
            case PLATFORM_ADMIN -> ticket.getTicketType() == TicketType.GENERAL_APP_FEEDBACK
                    && ticket.getReport() == null;
        };
    }

    private User currentUser(Authentication auth) {
        User user = users.findById(userId(auth)).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "User not found"));
        if (user.getAccountStatus() != AccountStatus.ACTIVE) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Active account required");
        }
        return user;
    }
    private static UUID userId(Authentication auth) {
        try { return UUID.fromString(auth.getName()); }
        catch (RuntimeException ex) { throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Invalid user identity"); }
    }
    private static TicketView view(Ticket t) {
        return new TicketView(t.getId(), t.getCreatedBy().getId(),
                t.getReport() == null ? null : t.getReport().getId(), t.getTicketType(), t.getSubject(),
                t.getDescription(), t.getStatus(), t.getCreatedAt(), t.getResolvedAt(),
                t.getReviewedBy() == null ? null : t.getReviewedBy().getId(), t.getResolutionNote());
    }
    private static ApiException badRequest(String detail) { return new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST, detail); }
    private static ApiException stateConflict(String detail) { return new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, detail); }

    public record CreateTicketRequest(@NotNull TicketType ticketType, UUID reportId,
            @NotBlank @Size(min=3,max=200) String subject, @NotBlank @Size(min=5,max=5000) String description) {
        public CreateTicketRequest {
            subject = subject == null ? null : subject.trim();
            description = description == null ? null : description.trim();
        }
    }
    public record UpdateTicketRequest(@NotBlank @Size(min=3,max=200) String subject,
            @NotBlank @Size(min=5,max=5000) String description) {
        public UpdateTicketRequest {
            subject = subject == null ? null : subject.trim();
            description = description == null ? null : description.trim();
        }
    }
    public record ConfirmResolutionRequest(@NotNull Boolean confirmed) {}
    public record ResolveTicketRequest(@NotBlank @Size(min=1,max=5000) String resolutionNote) {
        public ResolveTicketRequest {
            resolutionNote = resolutionNote == null ? null : resolutionNote.trim();
        }
    }
    public record TicketView(UUID id, UUID createdBy, UUID reportId, TicketType ticketType,
            String subject, String description, TicketStatus status, Instant createdAt, Instant resolvedAt,
            UUID reviewedBy, String resolutionNote) {}
}
