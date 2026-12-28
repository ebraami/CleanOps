package com.cleanops;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.TicketController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.*;
import com.cleanops.security.JwtService;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(TicketController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class TicketControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean TicketRepository tickets;
    @MockBean UserRepository users;
    @MockBean ReportRepository reports;
    @MockBean AssignmentRepository assignments;
    @MockBean AreaRepository areas;

    @Test void generalFeedbackCannotContainReportId() throws Exception {
        UUID userId = UUID.randomUUID();
        stubUser(userId, Role.CITIZEN);
        mvc.perform(post("/api/v1/tickets").header("Authorization", token(userId, Role.CITIZEN))
                        .contentType(MediaType.APPLICATION_JSON).content("""
                                {"ticketType":"GENERAL_APP_FEEDBACK","reportId":"123e4567-e89b-12d3-a456-426614174000","subject":"App issue","description":"Something failed"}
                                """))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
        verify(tickets, never()).save(any(Ticket.class));
    }

    @Test void reportIssueRequiresReportId() throws Exception {
        UUID userId = UUID.randomUUID();
        stubUser(userId, Role.CITIZEN);
        mvc.perform(post("/api/v1/tickets").header("Authorization", token(userId, Role.CITIZEN))
                        .contentType(MediaType.APPLICATION_JSON).content("""
                                {"ticketType":"REPORT_ISSUE","subject":"Report issue","description":"Please review this"}
                                """))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test void citizenMayCreateReportIssueForTheirReport() throws Exception {
        UUID userId = UUID.randomUUID();
        UUID reportId = UUID.randomUUID();
        User citizen = stubUser(userId, Role.CITIZEN);
        Report report = new Report(); report.setCitizen(citizen);
        when(reports.findById(reportId)).thenReturn(Optional.of(report));
        when(tickets.save(any(Ticket.class))).thenAnswer(i -> {
            Ticket t = i.getArgument(0); ReflectionTestUtils.setField(t, "id", UUID.randomUUID()); return t;
        });
        mvc.perform(post("/api/v1/tickets").header("Authorization", token(userId, Role.CITIZEN))
                        .contentType(MediaType.APPLICATION_JSON).content("""
                                {"ticketType":"REPORT_ISSUE","reportId":"%s","subject":"Missed pickup","description":"The report was not handled"}
                                """.formatted(reportId)))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.ticketType").value("REPORT_ISSUE"))
                .andExpect(jsonPath("$.status").value("OPEN"));
    }

    @Test void assignedActiveTeamMemberMayCreateReportIssue() throws Exception {
        UUID memberId = UUID.randomUUID(); UUID reportId = UUID.randomUUID(); UUID teamId = UUID.randomUUID();
        User member = stubUser(memberId, Role.TEAM_MEMBER);
        CleaningTeam team = new CleaningTeam(); ReflectionTestUtils.setField(team, "id", teamId); team.setActive(true);
        member.setTeam(team);
        User citizen = stubUser(UUID.randomUUID(), Role.CITIZEN);
        Report report = new Report(); report.setCitizen(citizen);
        ReflectionTestUtils.setField(report, "id", reportId);
        when(reports.findById(reportId)).thenReturn(Optional.of(report));
        Assignment assignment = new Assignment(); assignment.setTeam(team); assignment.setStatus(AssignmentStatus.ASSIGNED);
        when(assignments.findTopByReport_IdOrderByAssignedAtDesc(reportId)).thenReturn(Optional.of(assignment));
        when(tickets.save(any(Ticket.class))).thenAnswer(i -> {
            Ticket t = i.getArgument(0); ReflectionTestUtils.setField(t, "id", UUID.randomUUID()); return t;
        });

        mvc.perform(post("/api/v1/tickets").header("Authorization", token(memberId, Role.TEAM_MEMBER))
                        .contentType(MediaType.APPLICATION_JSON).content("""
                                {"ticketType":"REPORT_ISSUE","reportId":"%s","subject":"Missed pickup","description":"The assigned cleanup was missed"}
                                """.formatted(reportId)))
                .andExpect(status().isCreated());
    }

    @Test void unassignedTeamMemberCannotCreateReportIssue() throws Exception {
        UUID memberId = UUID.randomUUID(); UUID reportId = UUID.randomUUID();
        User member = stubUser(memberId, Role.TEAM_MEMBER);
        CleaningTeam memberTeam = new CleaningTeam(); ReflectionTestUtils.setField(memberTeam, "id", UUID.randomUUID());
        memberTeam.setActive(true); member.setTeam(memberTeam);
        Report report = new Report(); report.setCitizen(stubUser(UUID.randomUUID(), Role.CITIZEN));
        when(reports.findById(reportId)).thenReturn(Optional.of(report));
        when(assignments.findTopByReport_IdOrderByAssignedAtDesc(reportId)).thenReturn(Optional.empty());

        mvc.perform(post("/api/v1/tickets").header("Authorization", token(memberId, Role.TEAM_MEMBER))
                        .contentType(MediaType.APPLICATION_JSON).content("""
                                {"ticketType":"REPORT_ISSUE","reportId":"%s","subject":"Missed pickup","description":"The assigned cleanup was missed"}
                                """.formatted(reportId)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
        verify(tickets, never()).save(any(Ticket.class));
    }

    @Test void anotherUserCannotEditCreatorTicket() throws Exception {
        UUID ownerId = UUID.randomUUID(); UUID callerId = UUID.randomUUID(); UUID ticketId = UUID.randomUUID();
        User owner = stubUser(ownerId, Role.CITIZEN); stubUser(callerId, Role.CITIZEN);
        Ticket ticket = openTicket(owner); when(tickets.findById(ticketId)).thenReturn(Optional.of(ticket));
        mvc.perform(patch("/api/v1/tickets/" + ticketId).header("Authorization", token(callerId, Role.CITIZEN))
                        .contentType(MediaType.APPLICATION_JSON).content("""
                                {"subject":"Changed subject","description":"Changed description"}
                                """))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void creatorCanEditAndCancelOpenTicket() throws Exception {
        UUID userId = UUID.randomUUID(); UUID ticketId = UUID.randomUUID();
        User creator = stubUser(userId, Role.CITIZEN); Ticket ticket = openTicket(creator);
        when(tickets.findById(ticketId)).thenReturn(Optional.of(ticket));
        when(tickets.save(any(Ticket.class))).thenAnswer(i -> i.getArgument(0));
        String auth = token(userId, Role.CITIZEN);
        mvc.perform(patch("/api/v1/tickets/" + ticketId).header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("""
                                {"subject":"Updated subject","description":"Updated description"}
                                """))
                .andExpect(status().isOk()).andExpect(jsonPath("$.subject").value("Updated subject"));
        mvc.perform(delete("/api/v1/tickets/" + ticketId).header("Authorization", auth))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED"));
    }

    @Test void creatorCanConfirmOrRejectResolvedTicket() throws Exception {
        UUID userId = UUID.randomUUID(); UUID closedId = UUID.randomUUID(); UUID reopenId = UUID.randomUUID();
        User creator = stubUser(userId, Role.CITIZEN);
        Ticket close = openTicket(creator); close.setStatus(TicketStatus.RESOLVED);
        User reviewer = stubUser(UUID.randomUUID(), Role.OPERATIONS_MANAGER);
        close.setReviewedBy(reviewer); close.setResolutionNote("Cleanup confirmed. Please verify.");
        Ticket reopen = openTicket(creator); reopen.setStatus(TicketStatus.RESOLVED);
        when(tickets.findById(closedId)).thenReturn(Optional.of(close));
        when(tickets.findById(reopenId)).thenReturn(Optional.of(reopen));
        when(tickets.save(any(Ticket.class))).thenAnswer(i -> i.getArgument(0));
        String auth = token(userId, Role.CITIZEN);
        mvc.perform(post("/api/v1/tickets/" + closedId + "/confirm").header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"confirmed\":true}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CLOSED"))
                .andExpect(jsonPath("$.reviewedBy").value(reviewer.getId().toString()))
                .andExpect(jsonPath("$.resolutionNote").value("Cleanup confirmed. Please verify."));
        mvc.perform(post("/api/v1/tickets/" + reopenId + "/confirm").header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"confirmed\":false}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("IN_REVIEW"))
                .andExpect(jsonPath("$.resolvedAt").value(org.hamcrest.Matchers.nullValue()));
        // Rejecting a CM-resolved escalated ticket must return to ESCALATED and clear resolutionNote (#139).
        UUID cmId = UUID.randomUUID();
        User cm = stubUser(cmId, Role.COMPANY_MANAGER);
        UUID cmResolvedId = UUID.randomUUID();
        Ticket cmTicket = openTicket(creator);
        cmTicket.setStatus(TicketStatus.RESOLVED);
        cmTicket.setReviewedBy(cm);
        cmTicket.setResolutionNote("CM note to clear");
        when(tickets.findByIdForUpdate(cmResolvedId)).thenReturn(Optional.of(cmTicket));
        mvc.perform(post("/api/v1/tickets/" + cmResolvedId + "/confirm").header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"confirmed\":false}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("ESCALATED"))
                .andExpect(jsonPath("$.resolutionNote").value(org.hamcrest.Matchers.nullValue()));
    }

    @Test void operationsManagerSeesOnlyReportsInTheirAreas() throws Exception {
        UUID opsId = UUID.randomUUID(); UUID citizenId = UUID.randomUUID();
        User ops = stubUser(opsId, Role.OPERATIONS_MANAGER);
        CleaningTeam team = new CleaningTeam(); team.setOperationsManager(ops); team.setActive(true);
        Area area = new Area(); ReflectionTestUtils.setField(area, "id", UUID.randomUUID()); area.setTeam(team); area.setActive(true);
        Report inArea = reportIn(area, citizenId);
        Area otherArea = new Area(); ReflectionTestUtils.setField(otherArea, "id", UUID.randomUUID());
        Report outside = reportIn(otherArea, citizenId);
        Ticket visible = reportTicket(inArea, UUID.randomUUID());
        Ticket hidden = reportTicket(outside, UUID.randomUUID());
        when(areas.findAll()).thenReturn(java.util.List.of(area));
        when(tickets.findAll()).thenReturn(java.util.List.of(visible, hidden));

        mvc.perform(get("/api/v1/tickets").header("Authorization", token(opsId, Role.OPERATIONS_MANAGER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", org.hamcrest.Matchers.hasSize(1)))
                .andExpect(jsonPath("$[0].id").value(visible.getId().toString()));
    }

    @Test void companyManagerSeesEscalatedResolvedAndClosedCompanyTickets() throws Exception {
        UUID managerId = UUID.randomUUID(); UUID companyId = UUID.randomUUID(); UUID citizenId = UUID.randomUUID();
        User manager = stubUser(managerId, Role.COMPANY_MANAGER);
        Company company = new Company(); ReflectionTestUtils.setField(company, "id", companyId); manager.setCompany(company);
        Area area = new Area(); area.setCompany(company);
        Ticket escalated = reportTicket(reportIn(area, citizenId), UUID.randomUUID()); escalated.setStatus(TicketStatus.ESCALATED);
        Ticket resolved = reportTicket(reportIn(area, citizenId), UUID.randomUUID()); resolved.setStatus(TicketStatus.RESOLVED);
        Ticket closed = reportTicket(reportIn(area, citizenId), UUID.randomUUID()); closed.setStatus(TicketStatus.CLOSED);
        Ticket inReview = reportTicket(reportIn(area, citizenId), UUID.randomUUID()); inReview.setStatus(TicketStatus.IN_REVIEW);
        when(tickets.findAll()).thenReturn(java.util.List.of(escalated, resolved, closed, inReview));

        mvc.perform(get("/api/v1/tickets").header("Authorization", token(managerId, Role.COMPANY_MANAGER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", org.hamcrest.Matchers.hasSize(3)));
    }

    @Test void platformAdminSeesOnlyGeneralFeedback() throws Exception {
        UUID adminId = UUID.randomUUID(); UUID citizenId = UUID.randomUUID();
        stubUser(adminId, Role.PLATFORM_ADMIN);
        Ticket feedback = openTicket(stubUser(citizenId, Role.CITIZEN));
        Ticket issue = reportTicket(reportIn(new Area(), citizenId), UUID.randomUUID());
        when(tickets.findAll()).thenReturn(java.util.List.of(feedback, issue));
        mvc.perform(get("/api/v1/tickets").header("Authorization", token(adminId, Role.PLATFORM_ADMIN)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", org.hamcrest.Matchers.hasSize(1)))
                .andExpect(jsonPath("$[0].ticketType").value("GENERAL_APP_FEEDBACK"));
    }

    @Test void citizenListContainsOnlyOwnTickets() throws Exception {
        UUID citizenId = UUID.randomUUID(); User citizen = stubUser(citizenId, Role.CITIZEN);
        Ticket own = openTicket(citizen); Ticket other = openTicket(stubUser(UUID.randomUUID(), Role.CITIZEN));
        ReflectionTestUtils.setField(own, "id", UUID.randomUUID()); ReflectionTestUtils.setField(other, "id", UUID.randomUUID());
        when(tickets.findAll()).thenReturn(java.util.List.of(own, other));
        mvc.perform(get("/api/v1/tickets").header("Authorization", token(citizenId, Role.CITIZEN)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", org.hamcrest.Matchers.hasSize(1)))
                .andExpect(jsonPath("$[0].createdBy").value(citizenId.toString()));
    }

    @Test void creatorGetsStateConflictForNonOpenEditsAndNonResolvedConfirmation() throws Exception {
        UUID userId = UUID.randomUUID(); UUID ticketId = UUID.randomUUID(); User creator = stubUser(userId, Role.CITIZEN);
        Ticket ticket = openTicket(creator); ticket.setStatus(TicketStatus.CLOSED);
        when(tickets.findById(ticketId)).thenReturn(Optional.of(ticket));
        String auth = token(userId, Role.CITIZEN);
        mvc.perform(patch("/api/v1/tickets/" + ticketId).header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"subject\":\"New title\",\"description\":\"New details\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
        mvc.perform(delete("/api/v1/tickets/" + ticketId).header("Authorization", auth))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
        mvc.perform(post("/api/v1/tickets/" + ticketId + "/confirm").header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"confirmed\":true}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
    }

    @Test void platformAdminClaimsGeneralFeedbackAndOpsEscalatesAreaIssue() throws Exception {
        UUID adminId=UUID.randomUUID(), citizenId=UUID.randomUUID(), feedbackId=UUID.randomUUID();
        User admin=stubUser(adminId,Role.PLATFORM_ADMIN);
        Ticket feedback=openTicket(stubUser(citizenId,Role.CITIZEN));
        when(tickets.findByIdForUpdate(feedbackId)).thenReturn(Optional.of(feedback));
        when(tickets.save(any(Ticket.class))).thenAnswer(i->i.getArgument(0));
        mvc.perform(post("/api/v1/tickets/"+feedbackId+"/claim").header("Authorization",token(adminId,Role.PLATFORM_ADMIN)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("IN_REVIEW"));
        org.junit.jupiter.api.Assertions.assertEquals(admin,feedback.getReviewedBy());

        UUID opsId=UUID.randomUUID(), issueId=UUID.randomUUID(); User ops=stubUser(opsId,Role.OPERATIONS_MANAGER);
        CleaningTeam team=new CleaningTeam(); team.setActive(true); team.setOperationsManager(ops); Area area=new Area(); area.setActive(true); area.setTeam(team);
        Ticket issue=reportTicket(reportIn(area,citizenId),UUID.randomUUID()); issue.setStatus(TicketStatus.IN_REVIEW);
        when(tickets.findByIdForUpdate(issueId)).thenReturn(Optional.of(issue));
        mvc.perform(post("/api/v1/tickets/"+issueId+"/escalate").header("Authorization",token(opsId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("ESCALATED"));
    }

    @Test void onlyInReviewTicketCanBeClaimedAndResolutionRequiresNote() throws Exception {
        UUID adminId=UUID.randomUUID(), citizenId=UUID.randomUUID(), ticketId=UUID.randomUUID();
        stubUser(adminId,Role.PLATFORM_ADMIN);
        Ticket ticket=openTicket(stubUser(citizenId,Role.CITIZEN)); ticket.setStatus(TicketStatus.CLOSED);
        when(tickets.findByIdForUpdate(ticketId)).thenReturn(Optional.of(ticket));
        String auth=token(adminId,Role.PLATFORM_ADMIN);
        mvc.perform(post("/api/v1/tickets/"+ticketId+"/claim").header("Authorization",auth))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
        ticket.setStatus(TicketStatus.IN_REVIEW);
        mvc.perform(post("/api/v1/tickets/"+ticketId+"/resolve").header("Authorization",auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"resolutionNote\":\" \"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test void claimHandlesMissingReportLocationWithoutNpe() throws Exception {
        UUID opsId=UUID.randomUUID(), citizenId=UUID.randomUUID(), ticketId=UUID.randomUUID();
        stubUser(opsId,Role.OPERATIONS_MANAGER);
        Report malformed=new Report(); malformed.setCitizen(stubUser(citizenId,Role.CITIZEN));
        Ticket issue=reportTicket(malformed,ticketId);
        when(tickets.findByIdForUpdate(ticketId)).thenReturn(Optional.of(issue));
        mvc.perform(post("/api/v1/tickets/"+ticketId+"/claim").header("Authorization",token(opsId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    private User stubUser(UUID id, Role role) {
        User user = new User(); ReflectionTestUtils.setField(user, "id", id);
        user.setRole(role); user.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(id)).thenReturn(Optional.of(user)); return user;
    }
    private String token(UUID id, Role role) {
        return "Bearer " + jwt.generateToken(id, role.name(), AccountStatus.ACTIVE.name(), null, null);
    }
    private Ticket openTicket(User user) {
        Ticket ticket = new Ticket(); ticket.setCreatedBy(user); ticket.setTicketType(TicketType.GENERAL_APP_FEEDBACK);
        ticket.setSubject("App issue"); ticket.setDescription("Something failed"); return ticket;
    }
    private Report reportIn(Area area, UUID citizenId) {
        Report report = new Report(); Location location = new Location(); location.setArea(area);
        report.setLocation(location); report.setCitizen(stubUser(citizenId, Role.CITIZEN)); return report;
    }
    private Ticket reportTicket(Report report, UUID id) {
        Ticket ticket = new Ticket(); ReflectionTestUtils.setField(ticket, "id", id);
        ticket.setCreatedBy(report.getCitizen()); ticket.setReport(report); ticket.setTicketType(TicketType.REPORT_ISSUE);
        ticket.setSubject("Issue"); ticket.setDescription("Details"); return ticket;
    }
}
