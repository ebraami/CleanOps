package com.cleanops;

import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.AdminUserController;
import com.cleanops.controller.CompanyStaffController;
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
import org.springframework.test.web.servlet.RequestBuilder;

@WebMvcTest({CompanyStaffController.class, AdminUserController.class})
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class StaffModerationControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean UserRepository users;
    @MockBean CleaningTeamRepository teams;
    @MockBean CompanyRepository companies;

    @Test void managerSuspendsTeamMember() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User member = user(Role.TEAM_MEMBER, company, AccountStatus.ACTIVE);
        mvc.perform(staff(member, manager, "{\"accountStatus\":\"SUSPENDED\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.accountStatus").value("SUSPENDED"));
    }

    @Test void fullTeamRejectsReassignment() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User member = user(Role.TEAM_MEMBER, company, AccountStatus.ACTIVE);
        CleaningTeam team = team(company, false);
        team.setMaxMembers(1);
        when(teams.findByIdForUpdate(team.getId())).thenReturn(Optional.of(team));
        when(users.countByTeam_IdAndRoleAndAccountStatus(team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE))
                .thenReturn(1L);
        mvc.perform(staff(member, manager, "{\"teamId\":\"" + team.getId() + "\"}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CAPACITY_EXCEEDED"));
    }

    @Test void pendingStaffAndActiveTeamLeaderCannotBeSuspended() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User pending = user(Role.TEAM_MEMBER, company, AccountStatus.PENDING_APPROVAL);
        User ops = user(Role.OPERATIONS_MANAGER, company, AccountStatus.ACTIVE);
        CleaningTeam team = team(company, true);
        when(teams.findByOperationsManager_Id(ops.getId())).thenReturn(Optional.of(team));
        for (User target : new User[] {pending, ops}) {
            mvc.perform(staff(target, manager, "{\"accountStatus\":\"SUSPENDED\"}"))
                    .andExpect(status().isConflict());
        }
    }

    @Test void operationsManagerCannotGetTeamId() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company, AccountStatus.ACTIVE);
        User ops = user(Role.OPERATIONS_MANAGER, company, AccountStatus.ACTIVE);
        mvc.perform(staff(ops, manager, "{\"teamId\":\"" + UUID.randomUUID() + "\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test void adminSuspendsUserButNotSelf() throws Exception {
        User admin = user(Role.PLATFORM_ADMIN, null, AccountStatus.ACTIVE);
        User citizen = user(Role.CITIZEN, null, AccountStatus.ACTIVE);
        mvc.perform(adminStatus(citizen, admin, "SUSPENDED")).andExpect(status().isOk());
        mvc.perform(adminStatus(admin, admin, "SUSPENDED")).andExpect(status().isConflict());
        User deleted = user(Role.CITIZEN, null, AccountStatus.DELETED);
        mvc.perform(adminStatus(deleted, admin, "ACTIVE")).andExpect(status().isConflict());
        mvc.perform(adminStatus(citizen, user(Role.CITIZEN, null, AccountStatus.ACTIVE), "ACTIVE"))
                .andExpect(status().isForbidden());
    }

    private RequestBuilder staff(User target, User caller, String body) {
        return patch("/api/v1/companies/me/staff/" + target.getId()).header("Authorization", token(caller))
                .contentType(MediaType.APPLICATION_JSON).content(body);
    }

    private RequestBuilder adminStatus(User target, User caller, String status) {
        return patch("/api/v1/admin/users/" + target.getId() + "/status").header("Authorization", token(caller))
                .contentType(MediaType.APPLICATION_JSON).content("{\"accountStatus\":\"" + status + "\"}");
    }

    private Company company() {
        Company company = new Company();
        ReflectionTestUtils.setField(company, "id", UUID.randomUUID());
        company.setMaxOpsManagers(5);
        company.setMaxTeamMembers(10);
        when(companies.findByIdForUpdate(company.getId())).thenReturn(Optional.of(company));
        return company;
    }

    private CleaningTeam team(Company company, boolean active) {
        CleaningTeam team = new CleaningTeam();
        ReflectionTestUtils.setField(team, "id", UUID.randomUUID());
        team.setCompany(company);
        team.setActive(active);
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
