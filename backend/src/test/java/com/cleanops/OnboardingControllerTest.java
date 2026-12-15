package com.cleanops;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.OnboardingController;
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

@WebMvcTest(OnboardingController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class OnboardingControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean CompanyRepository companies;
    @MockBean UserRepository users;
    @MockBean ApplicationRepository applications;

    @Test void invalidInviteCodeReturnsProblemDetail404() throws Exception {
        when(companies.findByInviteCode("NOPE")).thenReturn(Optional.empty());
        mvc.perform(get("/api/v1/auth/invite-code/validate").param("code", "nope"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("INVALID_INVITE_CODE"));
    }

    @Test void inviteValidationReportsRemainingCapacity() throws Exception {
        CompanyApplication application = new CompanyApplication();
        application.setStatus(ApplicationStatus.APPROVED);
        Company company = new Company();
        ReflectionTestUtils.setField(company, "id", UUID.randomUUID());
        company.setName("Clean Co");
        company.setMaxOpsManagers(3);
        company.setMaxTeamMembers(8);
        company.setApplication(application);
        company.setActive(true);
        when(companies.findByInviteCode("INVITE1")).thenReturn(Optional.of(company));
        when(users.countByCompany_IdAndRoleAndAccountStatusIn(eq(company.getId()), eq(Role.OPERATIONS_MANAGER), anyList()))
                .thenReturn(1L);
        when(users.countByCompany_IdAndRoleAndAccountStatusIn(eq(company.getId()), eq(Role.TEAM_MEMBER), anyList()))
                .thenReturn(6L);

        mvc.perform(get("/api/v1/auth/invite-code/validate").param("code", "invite1"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.valid").value(true))
                .andExpect(jsonPath("$.remainingOpsManagers").value(2))
                .andExpect(jsonPath("$.remainingTeamMembers").value(2));
    }

    @Test void companyApplicationCreatesPendingManagerAndRecords() throws Exception {
        when(users.existsByEmail("mariam@example.com")).thenReturn(false);
        when(users.save(any(User.class))).thenAnswer(invocation -> {
            User user = invocation.getArgument(0);
            if (user.getId() == null) ReflectionTestUtils.setField(user, "id", UUID.randomUUID());
            return user;
        });
        when(applications.save(any(CompanyApplication.class))).thenAnswer(invocation -> {
            CompanyApplication app = invocation.getArgument(0);
            if (app.getId() == null) ReflectionTestUtils.setField(app, "id", UUID.randomUUID());
            if (app.getSubmittedAt() == null) app.setSubmittedAt(Instant.now());
            return app;
        });
        when(companies.save(any(Company.class))).thenAnswer(invocation -> {
            Company company = invocation.getArgument(0);
            if (company.getId() == null) ReflectionTestUtils.setField(company, "id", UUID.randomUUID());
            return company;
        });

        mvc.perform(post("/api/v1/auth/register/company-application").contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"fullName":"Mariam Mahfouz","email":"Mariam@Example.com","password":"Password123",
                                 "companyName":"Clean Co","regionName":"Cairo","contactEmail":"office@example.com",
                                 "maxOpsManagers":2,"maxTeamMembers":10}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.user.role").value("COMPANY_MANAGER"))
                .andExpect(jsonPath("$.user.accountStatus").value("PENDING_APPROVAL"))
                .andExpect(jsonPath("$.application.status").value("PENDING"));
        verify(applications).save(any(CompanyApplication.class));
        verify(companies).save(argThat(company -> Boolean.FALSE.equals(company.getActive())));
    }

    @Test void duplicateCompanyApplicantEmailReturns409ProblemDetail() throws Exception {
        when(users.existsByEmail("mariam@example.com")).thenReturn(true);
        mvc.perform(post("/api/v1/auth/register/company-application").contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"fullName":"Mariam Mahfouz","email":"Mariam@Example.com","password":"Password123",
                                 "companyName":"Clean Co","regionName":"Cairo","contactEmail":"office@example.com",
                                 "maxOpsManagers":2,"maxTeamMembers":10}
                                """))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("DUPLICATE_EMAIL"));
    }

    @Test void applicantCanReadAndWithdrawPendingApplication() throws Exception {
        UUID userId = UUID.randomUUID();
        User manager = new User();
        ReflectionTestUtils.setField(manager, "id", userId);
        manager.setRole(Role.COMPANY_MANAGER);
        manager.setAccountStatus(AccountStatus.PENDING_APPROVAL);
        when(users.findById(userId)).thenReturn(Optional.of(manager));
        CompanyApplication app = new CompanyApplication();
        ReflectionTestUtils.setField(app, "id", UUID.randomUUID());
        app.setApplicantUser(manager);
        app.setCompanyName("Clean Co");
        app.setRegionName("Cairo");
        app.setStatus(ApplicationStatus.PENDING);
        app.setSubmittedAt(Instant.now());
        when(applications.findFirstByApplicantUser_IdOrderBySubmittedAtDesc(userId)).thenReturn(Optional.of(app));
        String token = "Bearer " + jwt.generateToken(userId, Role.COMPANY_MANAGER.name(),
                AccountStatus.PENDING_APPROVAL.name(), null, null);

        mvc.perform(get("/api/v1/applications/me").header("Authorization", token))
                .andExpect(status().isOk()).andExpect(jsonPath("$.companyName").value("Clean Co"));
        mvc.perform(post("/api/v1/applications/me/withdraw").header("Authorization", token))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("WITHDRAWN"));
        verify(applications).save(app);
    }

    @Test void approvedApplicationCannotBeWithdrawn() throws Exception {
        UUID userId = UUID.randomUUID();
        User manager = new User();
        ReflectionTestUtils.setField(manager, "id", userId);
        manager.setRole(Role.COMPANY_MANAGER);
        manager.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(userId)).thenReturn(Optional.of(manager));
        CompanyApplication app = new CompanyApplication();
        app.setApplicantUser(manager);
        app.setStatus(ApplicationStatus.APPROVED);
        when(applications.findFirstByApplicantUser_IdOrderBySubmittedAtDesc(userId)).thenReturn(Optional.of(app));
        String token = "Bearer " + jwt.generateToken(userId, Role.COMPANY_MANAGER.name(),
                AccountStatus.ACTIVE.name(), null, null);

        mvc.perform(post("/api/v1/applications/me/withdraw").header("Authorization", token))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("APPLICATION_NOT_PENDING"));
        verify(applications, never()).save(any(CompanyApplication.class));
    }
}

