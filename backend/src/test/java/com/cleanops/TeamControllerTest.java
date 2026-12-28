package com.cleanops;

import static org.hamcrest.Matchers.hasSize;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.TeamController;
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

@WebMvcTest(TeamController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class TeamControllerTest {
    private static final String URL = "/api/v1/teams";

    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean UserRepository users;
    @MockBean CleaningTeamRepository teams;
    @MockBean AreaRepository areas;

    @Test void managerListsCompanyTeamsWithActiveCleanersCount() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om, 5, false);
        when(teams.findByCompany_Id(c.getId())).thenReturn(List.of(team));
        when(users.countByTeam_IdAndRoleAndAccountStatus(team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE))
                .thenReturn(3L);

        mvc.perform(get(URL).header("Authorization", token(manager)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)))
                .andExpect(jsonPath("$[0].activeCleanersCount").value(3))
                .andExpect(jsonPath("$[0].name").value("Team A"));
    }

    @Test void operationsManagerSeesOnlyOwnTeam() throws Exception {
        Company c = company();
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        team(c, om, 5, false);

        mvc.perform(get(URL).header("Authorization", token(om)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$", hasSize(1)));
    }

    @Test void teamMemberCannotListTeams() throws Exception {
        Company c = company();
        User member = user(Role.TEAM_MEMBER, c, AccountStatus.ACTIVE);
        mvc.perform(get(URL).header("Authorization", token(member))).andExpect(status().isForbidden());
    }

    @Test void createsInactiveTeam() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);

        mvc.perform(createReq(manager, om.getId()))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.active").value(false))
                .andExpect(jsonPath("$.name").value("Alpha"));
        verify(teams).saveAndFlush(any(CleaningTeam.class));
    }

    @Test void createRejectsInactiveCompany() throws Exception {
        Company c = company();
        c.setActive(false);
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);

        mvc.perform(createReq(manager, om.getId()))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("COMPANY_DEACTIVATED"));
    }

    @Test void createRejectsOpsManagerAlreadyLeadingATeam() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        team(c, om, 5, false);

        mvc.perform(createReq(manager, om.getId()))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
        verify(teams, never()).saveAndFlush(any(CleaningTeam.class));
    }

    @Test void createRejectsOpsManagerOfAnotherCompany() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User foreign = user(Role.OPERATIONS_MANAGER, company(), AccountStatus.ACTIVE);

        mvc.perform(createReq(manager, foreign.getId())).andExpect(status().isNotFound());
    }

    @Test void createRejectsInactiveOpsManager() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.PENDING_APPROVAL);

        mvc.perform(createReq(manager, om.getId()))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
    }

    @Test void createForbiddenForOperationsManager() throws Exception {
        Company c = company();
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        mvc.perform(createReq(om, om.getId())).andExpect(status().isForbidden());
    }

    @Test void activateFlipsTeamAndAreaTogether() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om, 5, false);
        Area area = area(c, team, false);
        when(users.countByTeam_IdAndRoleAndAccountStatus(team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE))
                .thenReturn(2L);

        mvc.perform(activate(manager, team)).andExpect(status().isOk())
                .andExpect(jsonPath("$.active").value(true));
        assertTrue(team.getActive());
        assertTrue(area.getActive());
    }

    @Test void activateWithoutPairedAreaConflicts() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om, 5, false);

        mvc.perform(activate(manager, team)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
        assertFalse(team.getActive());
    }

    @Test void activateWithoutActiveMemberConflicts() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om, 5, false);
        Area area = area(c, team, false);

        mvc.perform(activate(manager, team)).andExpect(status().isConflict());
        assertFalse(team.getActive());
        assertFalse(area.getActive());
    }

    @Test void activateWithInactiveOpsManagerConflicts() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.SUSPENDED);
        CleaningTeam team = team(c, om, 5, false);
        area(c, team, false);
        when(users.countByTeam_IdAndRoleAndAccountStatus(team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE))
                .thenReturn(2L);

        mvc.perform(activate(manager, team)).andExpect(status().isConflict());
        assertFalse(team.getActive());
    }

    @Test void activateOverMaxMembersConflicts() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om, 2, false);
        area(c, team, false);
        when(users.countByTeam_IdAndRoleAndAccountStatus(team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE))
                .thenReturn(3L);

        mvc.perform(activate(manager, team)).andExpect(status().isConflict());
        assertFalse(team.getActive());
    }

    @Test void activateForbiddenForOperationsManager() throws Exception {
        Company c = company();
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om, 5, false);
        mvc.perform(activate(om, team)).andExpect(status().isForbidden());
    }

    @Test void deactivatingTeamAlsoDeactivatesArea() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om, 5, true);
        Area area = area(c, team, true);

        mvc.perform(patchReq(manager, team, "{\"active\":false}")).andExpect(status().isOk());
        assertFalse(team.getActive());
        assertFalse(area.getActive());
    }

    @Test void maxMembersBelowActiveCleanersConflicts() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team = team(c, om, 6, false);
        when(users.countByTeam_IdAndRoleAndAccountStatus(team.getId(), Role.TEAM_MEMBER, AccountStatus.ACTIVE))
                .thenReturn(4L);

        mvc.perform(patchReq(manager, team, "{\"maxMembers\":3}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("CAPACITY_EXCEEDED"));
    }

    @Test void patchOfAnotherCompanysTeamReturns404() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        Company other = company();
        User otherOm = user(Role.OPERATIONS_MANAGER, other, AccountStatus.ACTIVE);
        CleaningTeam foreign = team(other, otherOm, 5, false);

        mvc.perform(patchReq(manager, foreign, "{\"name\":\"X\"}")).andExpect(status().isNotFound());
    }

    @Test void reassigningToAnOpsManagerWhoLeadsAnotherTeamConflicts() throws Exception {
        Company c = company();
        User manager = user(Role.COMPANY_MANAGER, c, AccountStatus.ACTIVE);
        User om1 = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        User om2 = user(Role.OPERATIONS_MANAGER, c, AccountStatus.ACTIVE);
        CleaningTeam team1 = team(c, om1, 5, false);
        team(c, om2, 5, false);

        mvc.perform(patchReq(manager, team1, "{\"opsManagerId\":\"" + om2.getId() + "\"}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
    }

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder createReq(
            User caller, UUID opsManagerId) {
        return post(URL).header("Authorization", token(caller)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"name\":\"Alpha\",\"opsManagerId\":\"" + opsManagerId + "\",\"maxMembers\":5}");
    }

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder activate(
            User caller, CleaningTeam team) {
        return post(URL + "/" + team.getId() + "/activate").header("Authorization", token(caller));
    }

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder patchReq(
            User caller, CleaningTeam team, String body) {
        return patch(URL + "/" + team.getId()).header("Authorization", token(caller))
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
        when(users.findByIdForUpdate(u.getId())).thenReturn(Optional.of(u));
        return u;
    }

    private CleaningTeam team(Company company, User om, Integer max, boolean active) {
        CleaningTeam t = new CleaningTeam();
        ReflectionTestUtils.setField(t, "id", UUID.randomUUID());
        t.setCompany(company);
        t.setOperationsManager(om);
        t.setName("Team A");
        t.setMaxMembers(max);
        t.setActive(active);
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
        return a;
    }

    private String token(User user) {
        return "Bearer " + jwt.generateToken(user.getId(), user.getRole().name(),
                AccountStatus.ACTIVE.name(), null, null);
    }
}