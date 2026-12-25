package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.*;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.Comparator;
import java.util.EnumSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** BE-3A company KPIs, following q3_7_company_stats_payload in docs/analytics/kpi_queries.sql. */
@RestController
@RequestMapping("/api/v1/stats/company")
public class CompanyStatsController {
    private static final Set<ReportStatus> OPEN = EnumSet.of(ReportStatus.SUBMITTED, ReportStatus.ANALYZED,
            ReportStatus.PENDING_AI, ReportStatus.ASSIGNED, ReportStatus.IN_PROGRESS,
            ReportStatus.PENDING_REVIEW, ReportStatus.REOPENED);
    private static final List<AccountStatus> OCCUPYING =
            List.of(AccountStatus.ACTIVE, AccountStatus.PENDING_APPROVAL);

    private final UserRepository users;
    private final CompanyRepository companies;
    private final AreaRepository areas;
    private final CleaningTeamRepository teams;
    private final ReportRepository reports;
    private final TicketRepository tickets;

    public CompanyStatsController(UserRepository users, CompanyRepository companies, AreaRepository areas,
                                  CleaningTeamRepository teams, ReportRepository reports,
                                  TicketRepository tickets) {
        this.users = users;
        this.companies = companies;
        this.areas = areas;
        this.teams = teams;
        this.reports = reports;
        this.tickets = tickets;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public CompanyStats stats(Authentication authentication) {
        User caller = currentUser(authentication);
        if (caller.getRole() != Role.COMPANY_MANAGER) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Only the Company Manager can do this");
        }
        if (caller.getCompany() == null) throw noCompany();
        Company c = companies.findById(caller.getCompany().getId()).orElseThrow(CompanyStatsController::noCompany);
        UUID cid = c.getId();

        List<Area> companyAreas = areas.findAll().stream()
                .filter(a -> a.getCompany().getId().equals(cid))
                .toList();
        Set<UUID> areaIds = companyAreas.stream().map(Area::getId).collect(Collectors.toSet());

        Map<UUID, List<Report>> byArea = reports.findAll().stream()
                .filter(r -> r.getStatus() != ReportStatus.CANCELLED)
                .filter(r -> areaIds.contains(r.getLocation().getArea().getId()))
                .collect(Collectors.groupingBy(r -> r.getLocation().getArea().getId()));
        List<Report> all = byArea.values().stream().flatMap(List::stream).toList();

        List<AreaRow> rows = companyAreas.stream().map(a -> {
            List<Report> rs = byArea.getOrDefault(a.getId(), List.of());
            long resolved = countResolved(rs);
            return new AreaRow(a.getName(), rs.size(), resolved, countOpen(rs), pct(resolved, rs.size()));
        }).sorted(Comparator.comparingLong(AreaRow::totalReports).reversed()
                .thenComparing(Comparator.comparingLong(AreaRow::openBacklogCount).reversed())
                .thenComparing(AreaRow::areaName)).toList();

        long ops = users.countByCompany_IdAndRoleAndAccountStatusIn(cid, Role.OPERATIONS_MANAGER, OCCUPYING);
        long members = users.countByCompany_IdAndRoleAndAccountStatusIn(cid, Role.TEAM_MEMBER, OCCUPYING);

        List<CleaningTeam> companyTeams = teams.findAll().stream()
                .filter(t -> t.getCompany().getId().equals(cid))
                .toList();
        long activeTeams = companyTeams.stream().filter(t -> Boolean.TRUE.equals(t.getActive())).count();

        long escalated = tickets.findAll().stream()
                .filter(t -> t.getTicketType() == TicketType.REPORT_ISSUE && t.getStatus() == TicketStatus.ESCALATED)
                .filter(t -> t.getReport() != null && areaIds.contains(t.getReport().getLocation().getArea().getId()))
                .count();

        long resolvedAll = countResolved(all);
        return new CompanyStats(cid, c.getName(), c.getRegionName(), all.size(), resolvedAll, countOpen(all),
                pct(resolvedAll, all.size()), rows,
                pct(ops, c.getMaxOpsManagers()), pct(members, c.getMaxTeamMembers()),
                activeTeams, companyTeams.size(), escalated);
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

    private static long countResolved(List<Report> rs) {
        return rs.stream().filter(r -> r.getStatus() == ReportStatus.RESOLVED).count();
    }

    private static long countOpen(List<Report> rs) {
        return rs.stream().filter(r -> OPEN.contains(r.getStatus())).count();
    }

    private static BigDecimal pct(long part, long total) {
        if (total == 0) return new BigDecimal("0.00");
        return BigDecimal.valueOf(part * 100L).divide(BigDecimal.valueOf(total), 2, RoundingMode.HALF_UP);
    }

    private static ApiException noCompany() {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "No company is linked to this account");
    }

    public record AreaRow(String areaName, long totalReports, long resolvedReports, long openBacklogCount,
                          BigDecimal resolutionRatePct) {}

    public record CompanyStats(UUID companyId, String companyName, String regionName, long totalReports,
                               long resolvedReports, long openBacklogCount, BigDecimal resolutionRatePct,
                               List<AreaRow> areas, BigDecimal opsManagerUtilizationPct,
                               BigDecimal teamMemberUtilizationPct, long activeTeamsCount,
                               long totalTeamsCount, long escalatedTicketsCount) {}
}