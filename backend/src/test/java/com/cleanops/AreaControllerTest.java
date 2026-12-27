package com.cleanops;

import static org.hamcrest.Matchers.hasSize;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.AreaController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.AreaRepository;
import com.cleanops.repository.CleaningTeamRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import java.math.BigDecimal;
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

@WebMvcTest(AreaController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class AreaControllerTest {
    private static final String URL = "/api/v1/areas";

    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean UserRepository users;
    @MockBean CleaningTeamRepository teams;
    @MockBean AreaRepository areas;

    @Test void managerListsCompanyAreas() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        Area area = area(c, team(c, om), false);
        when(areas.findByCompany_Id(c.getId())).thenReturn(List.of(area));

        mvc.perform(get(URL).header("Authorization", token(manager)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(1)));
    }

    @Test void operationsManagerSeesOnlyOwnArea() throws Exception {
        Company c = company();
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        area(c, team(c, om), true);

        mvc.perform(get(URL).header("Authorization", token(om)))
                .andExpect(status().isOk()).andExpect(jsonPath("$", hasSize(1)));
    }

    @Test void teamMemberCannotListAreas() throws Exception {
        Company c = company();
        User member = user(Role.TEAM_MEMBER, c, AccountStatus.ACTIVE);
        mvc.perform(get(URL).header("Authorization", token(member))).andExpect(status().isForbidden());
    }

    @Test void createsInactiveAreaForOwnTeam() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om);

        mvc.perform(createReq(manager, team.getId(), "5"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.active").value(false))
                .andExpect(jsonPath("$.name").value("Zone"));
        verify(areas).saveAndFlush(any(Area.class));
    }

    @Test void createConflictsWhenTeamAlreadyHasArea() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om);
        area(c, team, false);

        mvc.perform(createReq(manager, team.getId(), "5"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
        verify(areas, never()).saveAndFlush(any(Area.class));
    }

    @Test void createRejectsNonPositiveRadius() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om);

        mvc.perform(createReq(manager, team.getId(), "0"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test void createRejectsTeamOfAnotherCompany() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        Company other = company();
        User otherOm = user(Role.OPERATIONS_MANAGER, other, AccountStatus.ACTIVE);
        CleaningTeam foreign = team(other, otherOm);

        mvc.perform(createReq(manager, foreign.getId(), "5")).andExpect(status().isNotFound());
    }

    @Test void createForbiddenForOperationsManager() throws Exception {
        Company c = company();
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om);
        mvc.perform(createReq(om, team.getId(), "5")).andExpect(status().isForbidden());
    }

    @Test void patchUpdatesMetadataAndRadius() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        Area area = area(c, team(c, om), false);

        mvc.perform(patchReq(manager, area, "{\"name\":\"New name\",\"coverageRadiusKm\":7.5}"))
                .andExpect(status().isOk());
        assertEquals("New name", area.getName());
        assertEquals(0, new BigDecimal("7.5").compareTo(area.getCoverageRadiusKm()));
    }

    @Test void patchRejectsZeroRadius() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        Area area = area(c, team(c, om), false);

        mvc.perform(patchReq(manager, area, "{\"coverageRadiusKm\":0}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test void patchOfAnotherCompanysAreaReturns404() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        Company other = company();
        User otherOm = user(Role.OPERATIONS_MANAGER, other, AccountStatus.ACTIVE);
        Area foreign = area(other, team(other, otherOm), false);

        mvc.perform(patchReq(manager, foreign, "{\"name\":\"X\"}")).andExpect(status().isNotFound());
    }

    @Test void patchForbiddenForOperationsManager() throws Exception {
        Company c = company();
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        Area area = area(c, team(c, om), false);
        mvc.perform(patchReq(om, area, "{\"name\":\"X\"}")).andExpect(status().isForbidden());
    }

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder createReq(
            User caller, UUID teamId, String radius) {
        return post(URL).header("Authorization", token(caller)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"teamId\":\"" + teamId + "\",\"name\":\"Zone\",\"zoneCode\":\"Z1\","
                        + "\"centerLatitude\":30.05,\"centerLongitude\":31.3,"
                        + "\"coverageRadiusKm\":" + radius + ",\"description\":\"d\"}");
    }

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder patchReq(
            User caller, Area area, String body) {
        return patch(URL + "/" + area.getId()).header("Authorization", token(caller))
                .contentType(MediaType.APPLICATION_JSON).content(body);
    }

    private Company company() {
        Company c = new Company();
        ReflectionTestUtils.setField(c, "id", UUID.randomUUID());
        return c;
    }

    private User user(Role role, Company company, AccountStatus status) {
        User u = new User();
        ReflectionTestUtils.setField(u, "id", UUID.randomUUID());
        u.setFullName("User " + u.getId());
        u.setRole(role);
        u.setAccountStatus(status);
        u.setCompany(company);
        when(users.findById(u.getId())).thenReturn(Optional.of(u));
        return u;
    }

    private CleaningTeam team(Company company, User om) {
        CleaningTeam t = new CleaningTeam();
        ReflectionTestUtils.setField(t, "id", UUID.randomUUID());
        t.setCompany(company);
        t.setOperationsManager(om);
        t.setName("Team A");
        when(teams.findByIdForUpdate(t.getId())).thenReturn(Optional.of(t));
        when(teams.findByOperationsManager_Id(om.getId())).thenReturn(Optional.of(t));
        return t;
    }

    private Area area(Company company, CleaningTeam team, boolean active) {
        Area a = new Area();
        ReflectionTestUtils.setField(a, "id", UUID.randomUUID());
        a.setCompany(company);
        a.setTeam(team);
        a.setName("Area A");
        a.setCenterLatitude(30.0);
        a.setCenterLongitude(31.0);
        a.setCoverageRadiusKm(new BigDecimal("5"));
        a.setActive(active);
        when(areas.findByTeam_Id(team.getId())).thenReturn(Optional.of(a));
        when(areas.findById(a.getId())).thenReturn(Optional.of(a));
        when(areas.findByIdForUpdate(a.getId())).thenReturn(Optional.of(a));
        return a;
    }

    private String token(User user) {
        return "Bearer " + jwt.generateToken(user.getId(), user.getRole().name(),
                AccountStatus.ACTIVE.name(), null, null);
    }
}