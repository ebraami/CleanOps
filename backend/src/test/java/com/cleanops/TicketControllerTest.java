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
        Ticket reopen = openTicket(creator); reopen.setStatus(TicketStatus.RESOLVED);
        when(tickets.findById(closedId)).thenReturn(Optional.of(close));
        when(tickets.findById(reopenId)).thenReturn(Optional.of(reopen));
        when(tickets.save(any(Ticket.class))).thenAnswer(i -> i.getArgument(0));
        String auth = token(userId, Role.CITIZEN);
        mvc.perform(post("/api/v1/tickets/" + closedId + "/confirm").header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"confirmed\":true}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CLOSED"));
        mvc.perform(post("/api/v1/tickets/" + reopenId + "/confirm").header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"confirmed\":false}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("IN_REVIEW"));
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
}
