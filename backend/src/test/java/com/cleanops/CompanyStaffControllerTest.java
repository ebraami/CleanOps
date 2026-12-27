package com.cleanops;

import static org.hamcrest.Matchers.hasSize;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.CompanyStaffController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.CleaningTeamRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import java.util.List;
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

@WebMvcTest(CompanyStaffController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class CompanyStaffControllerTest {
    private static final String LIST = "/api/v1/companies/me/staff";

    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean UserRepository users;
    @MockBean CleaningTeamRepository teams;
    @MockBean com.cleanops.repository.CompanyRepository companies;

    @Test void managerListsStaffAndFilters() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User pending = user(Role.TEAM_MEMBER, company, AccountStatus.PENDING_APPROVAL);
        User ops = user(Role.OPERATIONS_MANAGER, company, AccountStatus.ACTIVE);
        when(users.findByCompany_IdAndRoleIn(eq(company.getId()), anyCollection())).thenReturn(List.of(pending, ops));

        mvc.perform(get(LIST).header("Authorization", token(manager)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(2)));
        mvc.perform(get(LIST).param("accountStatus", "PENDING_APPROVAL").header("Authorization", token(manager)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].id").value(pending.getId().toString()));
        mvc.perform(get(LIST).param("role", "OPERATIONS_MANAGER").header("Authorization", token(manager)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].id").value(ops.getId().toString()));
    }

    @Test void operationsManagerSeesOnlyOwnTeamMembers() throws Exception {
        Company company = company();
        User ops = user(Role.OPERATIONS_MANAGER, company, AccountStatus.ACTIVE);
        User member = user(Role.TEAM_MEMBER, company, AccountStatus.ACTIVE);
        when(users.findByTeam_OperationsManager_IdAndRole(ops.getId(), Role.TEAM_MEMBER)).thenReturn(List.of(member));

        mvc.perform(get(LIST).header("Authorization", token(ops)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].id").value(member.getId().toString()));
    }

    @Test void otherRolesCannotListStaff() throws Exception {
        Company company = company();
        for (Role role : new Role[] {Role.TEAM_MEMBER, Role.CITIZEN, Role.PLATFORM_ADMIN}) {
            mvc.perform(get(LIST).header("Authorization", token(user(role, company, AccountStatus.ACTIVE))))
                    .andExpect(status().isForbidden());
        }
    }

    @Test void approvesTeamMemberIntoOwnCompanyTeam() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User applicant = user(Role.TEAM_MEMBER, company, AccountStatus.PENDING_APPROVAL);
        CleaningTeam team = team(company, 5);
        when(users.countByTeam_IdAndRoleAndAccountStatus(team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE))
                .thenReturn(4L);

        mvc.perform(decide(applicant, manager, "APPROVED", team.getId()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accountStatus").value("ACTIVE"))
                .andExpect(jsonPath("$.teamId").value(team.getId().toString()));
        assertNotNull(applicant.getApprovedAt());
        verify(users).save(applicant);
    }

    @Test void fullTeamReturns409() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User applicant = user(Role.TEAM_MEMBER, company, AccountStatus.PENDING_APPROVAL);
        CleaningTeam team = team(company, 2);
        when(users.countByTeam_IdAndRoleAndAccountStatus(team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE))
                .thenReturn(2L);

        mvc.perform(decide(applicant, manager, "APPROVED", team.getId()))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CAPACITY_EXCEEDED"));
        verify(users, never()).save(applicant);
    }

    @Test void teamOfAnotherCompanyReturns404() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User applicant = user(Role.TEAM_MEMBER, company, AccountStatus.PENDING_APPROVAL);
        CleaningTeam foreign = team(company(), 5);

        mvc.perform(decide(applicant, manager, "APPROVED", foreign.getId()))
                .andExpect(status().isNotFound());
        verify(users, never()).save(applicant);
    }

    @Test void teamMemberNeedsTeamId() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User applicant = user(Role.TEAM_MEMBER, company, AccountStatus.PENDING_APPROVAL);

        mvc.perform(decide(applicant, manager, "APPROVED", null))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test void operationsManagerApprovalForbidsTeamId() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User applicant = user(Role.OPERATIONS_MANAGER, company, AccountStatus.PENDING_APPROVAL);
        CleaningTeam team = team(company, 5);

        mvc.perform(decide(applicant, manager, "APPROVED", team.getId()))
                .andExpect(status().isBadRequest());
        mvc.perform(decide(applicant, manager, "APPROVED", null))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accountStatus").value("ACTIVE"));
        assertNotNull(applicant.getApprovedAt());
    }

    @Test void rejectionClearsTeam() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User applicant = user(Role.TEAM_MEMBER, company, AccountStatus.PENDING_APPROVAL);
        applicant.setTeam(team(company, 5));

        mvc.perform(decide(applicant, manager, "REJECTED", null))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accountStatus").value("REJECTED"));
        assertNull(applicant.getTeam());
    }

    @Test void userOfAnotherCompanyReturns404() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User stranger = user(Role.TEAM_MEMBER, company(), AccountStatus.PENDING_APPROVAL);

        mvc.perform(decide(stranger, manager, "REJECTED", null))
                .andExpect(status().isNotFound());
        verify(users, never()).save(stranger);
    }

    @Test void alreadyDecidedAccountReturns409() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User active = user(Role.TEAM_MEMBER, company, AccountStatus.ACTIVE);

        mvc.perform(decide(active, manager, "REJECTED", null))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
    }

    @Test void onlyCompanyManagerMayDecide() throws Exception {
        Company company = company();
        User ops = user(Role.OPERATIONS_MANAGER, company, AccountStatus.ACTIVE);
        User applicant = user(Role.TEAM_MEMBER, company, AccountStatus.PENDING_APPROVAL);

        mvc.perform(decide(applicant, ops, "REJECTED", null))
                .andExpect(status().isForbidden());
    }

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder decide(
            User target, User caller, String decision, UUID teamId) {
        String body = String.format("{\"decision\":\"%s\",\"teamId\":%s}", decision,
                teamId == null ? "null" : "\"" + teamId + "\"");
        return patch(LIST + "/" + target.getId() + "/decision")
                .header("Authorization", token(caller))
                .contentType(MediaType.APPLICATION_JSON).content(body);
    }

    private Company company() {
        Company company = new Company();
        ReflectionTestUtils.setField(company, "id", UUID.randomUUID());
        when(companies.findByIdForUpdate(company.getId())).thenReturn(Optional.of(company));
        return company;
    }

    private CleaningTeam team(Company company, Integer maxMembers) {
        CleaningTeam team = new CleaningTeam();
        ReflectionTestUtils.setField(team, "id", UUID.randomUUID());
        team.setCompany(company);
        team.setMaxMembers(maxMembers);
        when(teams.findByIdForUpdate(team.getId())).thenReturn(Optional.of(team));
        return team;
    }

    private User user(Role role, Company company, AccountStatus status) {
        User user = new User();
        ReflectionTestUtils.setField(user, "id", UUID.randomUUID());
        user.setFullName("User " + user.getId());
        user.setRole(role);
        user.setAccountStatus(status);
        user.setCompany(company);
        when(users.findById(user.getId())).thenReturn(Optional.of(user));
        when(users.findByIdForUpdate(user.getId())).thenReturn(Optional.of(user));
        return user;
    }

    private String token(User user) {
        return "Bearer " + jwt.generateToken(user.getId(), user.getRole().name(),
                AccountStatus.ACTIVE.name(), null, null);
    }
}