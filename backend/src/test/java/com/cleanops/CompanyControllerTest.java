package com.cleanops;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.CompanyController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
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

@WebMvcTest(CompanyController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class CompanyControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean CompanyRepository companies;
    @MockBean UserRepository users;
    @MockBean com.cleanops.repository.CleaningTeamRepository teams;
    @MockBean com.cleanops.repository.AreaRepository areas;

    @Test void everyStaffRoleReadsOwnCompany() throws Exception {
        Company company = company();
        for (Role role : new Role[] {Role.COMPANY_MANAGER, Role.OPERATIONS_MANAGER, Role.TEAM_MEMBER}) {
            mvc.perform(get("/api/v1/companies/me").header("Authorization", token(user(role, company))))
                    .andExpect(status().isOk())
                    .andExpect(jsonPath("$.id").value(company.getId().toString()))
                    .andExpect(jsonPath("$.inviteCode").value("OLDCODE123"))
                    .andExpect(jsonPath("$.maxTeamMembers").value(10));
        }
    }

    @Test void citizenForbiddenAndStaffWithoutCompanyGets404() throws Exception {
        mvc.perform(get("/api/v1/companies/me").header("Authorization", token(user(Role.CITIZEN, null))))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/companies/me").header("Authorization", token(user(Role.TEAM_MEMBER, null))))
                .andExpect(status().isNotFound());
    }

    @Test void managerUpdatesProfileAndLimits() throws Exception {
        Company company = company();
        when(users.countByCompany_IdAndRoleAndAccountStatusIn(eq(company.getId()), eq(Role.OPERATIONS_MANAGER), anyList()))
                .thenReturn(2L);
        when(users.countByCompany_IdAndRoleAndAccountStatusIn(eq(company.getId()), eq(Role.TEAM_MEMBER), anyList()))
                .thenReturn(5L);

        mvc.perform(patch("/api/v1/companies/me").header("Authorization", token(user(Role.COMPANY_MANAGER, company)))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"description\":\"New text\",\"maxOpsManagers\":2,\"maxTeamMembers\":5}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.description").value("New text"))
                .andExpect(jsonPath("$.maxOpsManagers").value(2))
                .andExpect(jsonPath("$.maxTeamMembers").value(5));
        verify(companies).saveAndFlush(company);
    }

    @Test void limitsBelowOccupiedStaffReturn409() throws Exception {
        Company company = company();
        when(users.countByCompany_IdAndRoleAndAccountStatusIn(eq(company.getId()), eq(Role.TEAM_MEMBER), anyList()))
                .thenReturn(6L);

        mvc.perform(patch("/api/v1/companies/me").header("Authorization", token(user(Role.COMPANY_MANAGER, company)))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"maxTeamMembers\":5}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CAPACITY_EXCEEDED"));
        verify(companies, never()).saveAndFlush(any(Company.class));
    }

    @Test void invalidLimitReturns400AndNonManagerIsForbidden() throws Exception {
        Company company = company();
        mvc.perform(patch("/api/v1/companies/me").header("Authorization", token(user(Role.COMPANY_MANAGER, company)))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"maxOpsManagers\":0}"))
                .andExpect(status().isBadRequest());
        mvc.perform(patch("/api/v1/companies/me").header("Authorization", token(user(Role.OPERATIONS_MANAGER, company)))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"description\":\"x\"}"))
                .andExpect(status().isForbidden());
    }

    @Test void regenerateRetriesOnCollisionAndReplacesCode() throws Exception {
        Company company = company();
        when(companies.existsByInviteCode(any())).thenReturn(true, false);

        mvc.perform(post("/api/v1/companies/me/invite-code/regenerate")
                        .header("Authorization", token(user(Role.COMPANY_MANAGER, company))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.inviteCode").value(org.hamcrest.Matchers.matchesPattern("[A-Z0-9]{10}")));
        verify(companies, times(2)).existsByInviteCode(any());
        org.junit.jupiter.api.Assertions.assertNotEquals("OLDCODE123", company.getInviteCode());
    }

    @Test void onlyManagerMayRegenerate() throws Exception {
        Company company = company();
        mvc.perform(post("/api/v1/companies/me/invite-code/regenerate")
                        .header("Authorization", token(user(Role.OPERATIONS_MANAGER, company))))
                .andExpect(status().isForbidden());
        verify(companies, never()).saveAndFlush(any(Company.class));
    }

    @Test void managerChangesCompanyActiveStatus() throws Exception {
        Company company = company();
        User manager = user(Role.COMPANY_MANAGER, company);
        org.mockito.Mockito.when(companies.findByIdForUpdate(company.getId()))
                .thenReturn(java.util.Optional.of(company));
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders
                        .patch("/api/v1/companies/me").header("Authorization", token(manager))
                        .contentType("application/json").content("{\"active\":false}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.active").value(false));
        // Company Manager must NOT be able to self-reactivate a deactivated company (#145).
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders
                        .patch("/api/v1/companies/me").header("Authorization", token(manager))
                        .contentType("application/json").content("{\"active\":true}"))
                .andExpect(status().isForbidden());
    }

    private Company company() {
        Company company = new Company();
        ReflectionTestUtils.setField(company, "id", UUID.randomUUID());
        company.setName("CleanCo");
        company.setRegionName("Cairo");
        company.setContactEmail("office@example.com");
        company.setInviteCode("OLDCODE123");
        company.setMaxOpsManagers(3);
        company.setMaxTeamMembers(10);
        company.setActive(true);
        when(companies.findByIdForUpdate(company.getId())).thenReturn(Optional.of(company));
        return company;
    }

    private User user(Role role, Company company) {
        User user = new User();
        ReflectionTestUtils.setField(user, "id", UUID.randomUUID());
        user.setRole(role);
        user.setAccountStatus(AccountStatus.ACTIVE);
        user.setCompany(company);
        when(users.findById(user.getId())).thenReturn(Optional.of(user));
        return user;
    }

    private String token(User user) {
        return "Bearer " + jwt.generateToken(user.getId(), user.getRole().name(),
                AccountStatus.ACTIVE.name(), null, null);
    }
}