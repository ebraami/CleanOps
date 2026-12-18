package com.cleanops;

import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.CompanyStatsController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.*;
import com.cleanops.security.JwtService;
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

/** BE-3A: GET /api/v1/stats/company, verified against q3_7_company_stats_payload in seed_expected_outputs.json. */
@WebMvcTest(CompanyStatsController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class CompanyStatsControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean UserRepository users;
    @MockBean CompanyRepository companies;
    @MockBean AreaRepository areas;
    @MockBean CleaningTeamRepository teams;
    @MockBean ReportRepository reports;
    @MockBean TicketRepository tickets;

    @Test void companyManagerGetsPayloadMatchingSeedExpectedOutput() throws Exception {
        UUID managerId = UUID.randomUUID();
        Company company = company(UUID.fromString("40000000-0000-0000-0000-000000000001"),
                "GreenCairo Waste Services", "Cairo Governorate", 5, 25);
        User manager = user(managerId, Role.COMPANY_MANAGER, company);

        Company other = company(UUID.randomUUID(), "Other Co", "Giza", 1, 1);
        CleaningTeam t1 = team(company, true), t2 = team(company, true), t3 = team(other, true);
        Area heliopolis = area(company, t1, "Heliopolis District");
        Area nasr = area(company, t2, "Nasr City District");
        Area foreign = area(other, t3, "Foreign Area");

        Report r1 = report(heliopolis, ReportStatus.RESOLVED);
        Report r2 = report(heliopolis, ReportStatus.IN_PROGRESS);
        Report r3 = report(nasr, ReportStatus.SUBMITTED);
        Report cancelled = report(nasr, ReportStatus.CANCELLED);     // must be excluded
        Report foreignReport = report(foreign, ReportStatus.RESOLVED); // other company, must be excluded

        Ticket escalated = ticket(r2, TicketType.REPORT_ISSUE, TicketStatus.ESCALATED);
        Ticket open = ticket(r3, TicketType.REPORT_ISSUE, TicketStatus.OPEN);
        Ticket foreignEscalated = ticket(foreignReport, TicketType.REPORT_ISSUE, TicketStatus.ESCALATED);
        Ticket feedback = ticket(null, TicketType.GENERAL_APP_FEEDBACK, TicketStatus.ESCALATED);

        when(users.findById(managerId)).thenReturn(Optional.of(manager));
        when(companies.findById(company.getId())).thenReturn(Optional.of(company));
        when(areas.findAll()).thenReturn(List.of(nasr, foreign, heliopolis));
        when(teams.findAll()).thenReturn(List.of(t1, t2, t3));
        when(reports.findAll()).thenReturn(List.of(r1, r2, r3, cancelled, foreignReport));
        when(tickets.findAll()).thenReturn(List.of(escalated, open, foreignEscalated, feedback));
        when(users.countByCompany_IdAndRoleAndAccountStatusIn(eq(company.getId()),
                eq(Role.OPERATIONS_MANAGER), any())).thenReturn(2L);
        when(users.countByCompany_IdAndRoleAndAccountStatusIn(eq(company.getId()),
                eq(Role.TEAM_MEMBER), any())).thenReturn(4L);

        mvc.perform(get("/api/v1/stats/company").header("Authorization", token(managerId, Role.COMPANY_MANAGER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.companyId").value("40000000-0000-0000-0000-000000000001"))
                .andExpect(jsonPath("$.companyName").value("GreenCairo Waste Services"))
                .andExpect(jsonPath("$.regionName").value("Cairo Governorate"))
                .andExpect(jsonPath("$.totalReports").value(3))
                .andExpect(jsonPath("$.resolvedReports").value(1))
                .andExpect(jsonPath("$.openBacklogCount").value(2))
                .andExpect(jsonPath("$.resolutionRatePct").value(33.33))
                .andExpect(jsonPath("$.areas.length()").value(2))
                .andExpect(jsonPath("$.areas[0].areaName").value("Heliopolis District"))
                .andExpect(jsonPath("$.areas[0].totalReports").value(2))
                .andExpect(jsonPath("$.areas[0].resolvedReports").value(1))
                .andExpect(jsonPath("$.areas[0].openBacklogCount").value(1))
                .andExpect(jsonPath("$.areas[0].resolutionRatePct").value(50.0))
                .andExpect(jsonPath("$.areas[1].areaName").value("Nasr City District"))
                .andExpect(jsonPath("$.areas[1].totalReports").value(1))
                .andExpect(jsonPath("$.areas[1].resolvedReports").value(0))
                .andExpect(jsonPath("$.areas[1].openBacklogCount").value(1))
                .andExpect(jsonPath("$.areas[1].resolutionRatePct").value(0.0))
                .andExpect(jsonPath("$.opsManagerUtilizationPct").value(40.0))
                .andExpect(jsonPath("$.teamMemberUtilizationPct").value(16.0))
                .andExpect(jsonPath("$.activeTeamsCount").value(2))
                .andExpect(jsonPath("$.totalTeamsCount").value(2))
                .andExpect(jsonPath("$.escalatedTicketsCount").value(1));
    }

    @Test void nonManagerRolesGet403() throws Exception {
        for (Role role : List.of(Role.OPERATIONS_MANAGER, Role.TEAM_MEMBER, Role.CITIZEN)) {
            UUID id = UUID.randomUUID();
            when(users.findById(id)).thenReturn(Optional.of(user(id, role, null)));
            mvc.perform(get("/api/v1/stats/company").header("Authorization", token(id, role)))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
        }
    }

    @Test void managerWithoutCompanyGets404() throws Exception {
        UUID id = UUID.randomUUID();
        when(users.findById(id)).thenReturn(Optional.of(user(id, Role.COMPANY_MANAGER, null)));
        mvc.perform(get("/api/v1/stats/company").header("Authorization", token(id, Role.COMPANY_MANAGER)))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("NOT_FOUND"));
    }

    @Test void companyWithNoActivityReturnsZeroes() throws Exception {
        UUID id = UUID.randomUUID();
        Company company = company(UUID.randomUUID(), "Empty Co", "Cairo", 2, 8);
        when(users.findById(id)).thenReturn(Optional.of(user(id, Role.COMPANY_MANAGER, company)));
        when(companies.findById(company.getId())).thenReturn(Optional.of(company));
        when(areas.findAll()).thenReturn(List.of());
        when(teams.findAll()).thenReturn(List.of());
        when(reports.findAll()).thenReturn(List.of());
        when(tickets.findAll()).thenReturn(List.of());
        mvc.perform(get("/api/v1/stats/company").header("Authorization", token(id, Role.COMPANY_MANAGER)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.totalReports").value(0))
                .andExpect(jsonPath("$.resolutionRatePct").value(0.0))
                .andExpect(jsonPath("$.areas.length()").value(0))
                .andExpect(jsonPath("$.opsManagerUtilizationPct").value(0.0))
                .andExpect(jsonPath("$.escalatedTicketsCount").value(0));
    }

    @Test void unauthenticatedRequestIsRejected() throws Exception {
        mvc.perform(get("/api/v1/stats/company")).andExpect(status().isUnauthorized());
    }

    private User user(UUID id, Role role, Company company) {
        User u = new User(); ReflectionTestUtils.setField(u, "id", id);
        u.setFullName("Test User"); u.setEmail("test@example.com"); u.setRole(role);
        u.setAccountStatus(AccountStatus.ACTIVE); u.setCompany(company); return u;
    }
    private Company company(UUID id, String name, String region, int maxOps, int maxTm) {
        Company c = new Company(); ReflectionTestUtils.setField(c, "id", id);
        c.setName(name); c.setRegionName(region); c.setMaxOpsManagers(maxOps); c.setMaxTeamMembers(maxTm); return c;
    }
    private CleaningTeam team(Company company, boolean active) {
        CleaningTeam t = new CleaningTeam(); ReflectionTestUtils.setField(t, "id", UUID.randomUUID());
        t.setCompany(company); t.setName("Team"); t.setActive(active); return t;
    }
    private Area area(Company company, CleaningTeam team, String name) {
        Area a = new Area(); ReflectionTestUtils.setField(a, "id", UUID.randomUUID());
        a.setCompany(company); a.setTeam(team); a.setName(name); a.setActive(true); return a;
    }
    private Report report(Area area, ReportStatus status) {
        Location l = new Location(); ReflectionTestUtils.setField(l, "id", UUID.randomUUID()); l.setArea(area);
        Report r = new Report(); ReflectionTestUtils.setField(r, "id", UUID.randomUUID());
        r.setLocation(l); r.setStatus(status); return r;
    }
    private Ticket ticket(Report report, TicketType type, TicketStatus status) {
        Ticket t = new Ticket(); ReflectionTestUtils.setField(t, "id", UUID.randomUUID());
        t.setReport(report); t.setTicketType(type); t.setStatus(status); return t;
    }
    private String token(UUID id, Role role) {
        return "Bearer " + jwt.generateToken(id, role.name(), AccountStatus.ACTIVE.name(), null, null);
    }
}