package com.cleanops;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.AdminApplicationController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import java.time.Instant;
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

@WebMvcTest(AdminApplicationController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class AdminApplicationControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean ApplicationRepository applications;
    @MockBean CompanyRepository companies;
    @MockBean UserRepository users;

    @Test void mobileRoleCannotListAdminApplications() throws Exception {
        UUID userId = UUID.randomUUID(); User mobile = user(userId, Role.CITIZEN);
        when(users.findById(userId)).thenReturn(Optional.of(mobile));
        mvc.perform(get("/api/v1/admin/applications").header("Authorization", token(userId, Role.CITIZEN)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void adminApprovesPendingApplicationAndActivatesCompany() throws Exception {
        UUID adminId = UUID.randomUUID(); UUID applicantId = UUID.randomUUID(); UUID appId = UUID.randomUUID();
        User admin = user(adminId, Role.PLATFORM_ADMIN); User manager = user(applicantId, Role.COMPANY_MANAGER);
        manager.setAccountStatus(AccountStatus.PENDING_APPROVAL);
        CompanyApplication app = application(appId, manager);
        when(users.findById(adminId)).thenReturn(Optional.of(admin));
        when(users.findByIdForUpdate(applicantId)).thenReturn(Optional.of(manager));
        when(applications.findByIdForUpdate(appId)).thenReturn(Optional.of(app));
        when(companies.findByApplication_Id(appId)).thenReturn(Optional.empty());
        when(companies.existsByInviteCode(any())).thenReturn(false);
        when(companies.save(any(Company.class))).thenAnswer(i -> {
            Company c = i.getArgument(0); ReflectionTestUtils.setField(c, "id", UUID.randomUUID()); return c;
        });
        mvc.perform(post("/api/v1/admin/applications/" + appId + "/approve")
                        .header("Authorization", token(adminId, Role.PLATFORM_ADMIN)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.application.status").value("APPROVED"))
                .andExpect(jsonPath("$.company.active").value(true)).andExpect(jsonPath("$.company.inviteCode").isNotEmpty());
        verify(users).save(manager);
        verify(companies).save(argThat(c -> Boolean.TRUE.equals(c.getActive())));
    }

    @Test void adminRejectsPendingApplication() throws Exception {
        UUID adminId = UUID.randomUUID(); UUID applicantId = UUID.randomUUID(); UUID appId = UUID.randomUUID();
        User admin = user(adminId, Role.PLATFORM_ADMIN); User manager = user(applicantId, Role.COMPANY_MANAGER);
        manager.setAccountStatus(AccountStatus.PENDING_APPROVAL);
        CompanyApplication app = application(appId, manager);
        when(users.findById(adminId)).thenReturn(Optional.of(admin));
        when(users.findByIdForUpdate(applicantId)).thenReturn(Optional.of(manager));
        when(applications.findByIdForUpdate(appId)).thenReturn(Optional.of(app));
        when(applications.save(any(CompanyApplication.class))).thenAnswer(i -> i.getArgument(0));
        mvc.perform(post("/api/v1/admin/applications/" + appId + "/reject")
                        .header("Authorization", token(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"rejectionReason\":\"Incomplete registration\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("REJECTED"))
                .andExpect(jsonPath("$.rejectionReason").value("Incomplete registration"));
        org.junit.jupiter.api.Assertions.assertEquals(AccountStatus.REJECTED, manager.getAccountStatus());
    }

    @Test void blankRejectionReasonReturns400ValidationProblem() throws Exception {
        UUID adminId = UUID.randomUUID(); UUID appId = UUID.randomUUID();
        User admin = user(adminId, Role.PLATFORM_ADMIN);
        when(users.findById(adminId)).thenReturn(Optional.of(admin));
        mvc.perform(post("/api/v1/admin/applications/" + appId + "/reject")
                        .header("Authorization", token(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"rejectionReason\":\"  \"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test void onlyPendingApplicationsCanBeApprovedOrRejected() throws Exception {
        UUID adminId = UUID.randomUUID(); UUID applicantId = UUID.randomUUID();
        UUID approvedId = UUID.randomUUID(); UUID rejectedId = UUID.randomUUID();
        User admin = user(adminId, Role.PLATFORM_ADMIN); User manager = user(applicantId, Role.COMPANY_MANAGER);
        CompanyApplication approved = application(approvedId, manager); approved.setStatus(ApplicationStatus.APPROVED);
        CompanyApplication rejected = application(rejectedId, manager); rejected.setStatus(ApplicationStatus.REJECTED);
        when(users.findById(adminId)).thenReturn(Optional.of(admin));
        when(applications.findByIdForUpdate(approvedId)).thenReturn(Optional.of(approved));
        when(applications.findByIdForUpdate(rejectedId)).thenReturn(Optional.of(rejected));
        String auth = token(adminId, Role.PLATFORM_ADMIN);

        mvc.perform(post("/api/v1/admin/applications/" + approvedId + "/approve").header("Authorization", auth))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
        mvc.perform(post("/api/v1/admin/applications/" + rejectedId + "/reject").header("Authorization", auth)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"rejectionReason\":\"No longer pending\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
        verify(companies, never()).save(any(Company.class));
    }

    private User user(UUID id, Role role) {
        User user = new User(); ReflectionTestUtils.setField(user, "id", id);
        user.setFullName("Test User"); user.setEmail("test@example.com"); user.setRole(role);
        user.setAccountStatus(AccountStatus.ACTIVE); return user;
    }
    private CompanyApplication application(UUID id, User manager) {
        CompanyApplication app = new CompanyApplication(); ReflectionTestUtils.setField(app, "id", id);
        app.setApplicantUser(manager); app.setCompanyName("CleanCo"); app.setRegionName("Cairo");
        app.setContactEmail("contact@example.com"); app.setMaxOpsManagers(2); app.setMaxTeamMembers(8);
        app.setStatus(ApplicationStatus.PENDING); app.setSubmittedAt(Instant.now()); return app;
    }
    private String token(UUID id, Role role) {
        return "Bearer " + jwt.generateToken(id, role.name(), AccountStatus.ACTIVE.name(), null, null);
    }
}
