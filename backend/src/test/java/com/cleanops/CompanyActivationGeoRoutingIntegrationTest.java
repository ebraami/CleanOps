package com.cleanops;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.cleanops.model.*;
import com.cleanops.repository.*;
import com.cleanops.security.JwtService;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** BE-4A: Setup Mode -> Activate -> Citizen geo-routing, through the real controllers, services and DB. */
@SpringBootTest(properties = {
        "spring.datasource.url=jdbc:h2:mem:be4a;MODE=PostgreSQL;DB_CLOSE_DELAY=-1;DATABASE_TO_LOWER=TRUE",
        "supabase.url=https://test.supabase.co",
        "supabase.storage-bucket=cleanops-media",
        // Nothing listens here, so reports are saved as PENDING_AI without calling a real AI service.
        "AI_SERVICE_URL=http://127.0.0.1:1"
})
@AutoConfigureMockMvc
class CompanyActivationGeoRoutingIntegrationTest {

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper mapper;
    @Autowired JwtService jwt;
    @Autowired UserRepository users;
    @Autowired CompanyRepository companies;
    @Autowired ApplicationRepository applications;
    @Autowired CleaningTeamRepository teams;
    @Autowired AreaRepository areas;

    @Test
    void setupThenActivateThenCitizenReportIsRouted() throws Exception {
        Company company = approvedCompany("alpha", "ALPHA12345");
        User manager = company.getManager();

        // 1. Fresh company is in Setup Mode
        send(manager, get("/api/v1/stats/company"), null)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.activeTeamsCount").value(0));

        // 2. Staff register with the invite code; approve the Operations Manager
        User om = registerStaff("ALPHA12345", "OPERATIONS_MANAGER", "om@alpha.test");
        User cleaner = registerStaff("ALPHA12345", "TEAM_MEMBER", "tm@alpha.test");
        decide(manager, om, "{\"decision\":\"APPROVED\"}").andExpect(status().isOk());

        // 3. Create the Team, then approve the Team Member into it
        String teamId = id(send(manager, post("/api/v1/teams"),
                "{\"name\":\"Team A\",\"opsManagerId\":\"" + om.getId() + "\",\"maxMembers\":3}")
                .andExpect(status().isCreated()));
        decide(manager, cleaner, "{\"decision\":\"APPROVED\",\"teamId\":\"" + teamId + "\"}")
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.teamId").value(teamId));

        // 4. Activation before pairing an Area is rejected
        send(manager, post("/api/v1/teams/" + teamId + "/activate"), null)
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("STATE_CONFLICT"));

        // 5. Pair the Area, activate, verify both flags
        String areaId = id(send(manager, post("/api/v1/areas"), areaJson(teamId, "30.0444", "31.2357", "5"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.active").value(false)));
        send(manager, post("/api/v1/teams/" + teamId + "/activate"), null)
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.active").value(true));
        assertTrue(teams.findById(UUID.fromString(teamId)).orElseThrow().getActive());
        assertTrue(areas.findById(UUID.fromString(areaId)).orElseThrow().getActive());
        send(manager, get("/api/v1/stats/company"), null)
                .andExpect(jsonPath("$.activeTeamsCount").value(1));

        // 6. Inside the radius (~0.6 km) is routed to this Area; outside (~11.7 km) is rejected
        User citizen = user("citizen@test.io", Role.CITIZEN);
        send(citizen, post("/api/v1/reports"), reportJson("30.0500", citizen.getId()))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.location.areaId").value(areaId));
        send(citizen, post("/api/v1/reports"), reportJson("30.1500", citizen.getId()))
                .andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.code").value("AREA_NOT_SERVED"));
        send(manager, get("/api/v1/stats/company"), null)
                .andExpect(jsonPath("$.totalReports").value(1))
                .andExpect(jsonPath("$.openBacklogCount").value(1));

        // 7. Invalid coordinates and radius
        String[][] bad = {
                {"91", "31.2", "5"}, {"-91", "31.2", "5"}, {"30", "181", "5"}, {"30", "-181", "5"},
                {"30", "31.2", "0"}, {"30", "31.2", "-1"}, {"\"NaN\"", "31.2", "5"}, {"30", "\"NaN\"", "5"}};
        for (String[] b : bad) {
            send(manager, patch("/api/v1/areas/" + areaId),
                    "{\"centerLatitude\":" + b[0] + ",\"centerLongitude\":" + b[1]
                            + ",\"coverageRadiusKm\":" + b[2] + "}")
                    .andExpect(status().isBadRequest())
                    .andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
        }

        // 8. BOLA: another company cannot touch this company's staff, team or area
        User intruder = approvedCompany("beta", "BETA123456").getManager();
        User pending = registerStaff("ALPHA12345", "TEAM_MEMBER", "tm2@alpha.test");
        send(intruder, patch("/api/v1/teams/" + teamId), "{\"name\":\"hacked\"}")
                .andExpect(status().isNotFound());
        send(intruder, post("/api/v1/teams/" + teamId + "/activate"), null)
                .andExpect(status().isNotFound());
        send(intruder, patch("/api/v1/areas/" + areaId), "{\"name\":\"hacked\"}")
                .andExpect(status().isNotFound());
        send(intruder, post("/api/v1/areas"), areaJson(teamId, "30", "31", "5"))
                .andExpect(status().isNotFound());
        decide(intruder, pending, "{\"decision\":\"REJECTED\"}").andExpect(status().isNotFound());
        assertEquals(AccountStatus.PENDING_APPROVAL,
                users.findById(pending.getId()).orElseThrow().getAccountStatus());

        // 9. Regenerating the invite code kills the old one immediately
        send(manager, post("/api/v1/companies/me/invite-code/regenerate"), null).andExpect(status().isOk());
        mvc.perform(post("/api/v1/auth/register/staff").contentType(MediaType.APPLICATION_JSON)
                        .content(staffJson("ALPHA12345", "TEAM_MEMBER", "late@alpha.test")))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("INVALID_INVITE_CODE"));
    }

    private ResultActions send(User caller, MockHttpServletRequestBuilder request, String body) throws Exception {
        request.header("Authorization", "Bearer " + jwt.generateToken(caller.getId(), caller.getRole().name(),
                AccountStatus.ACTIVE.name(), null, null));
        if (body != null) request.contentType(MediaType.APPLICATION_JSON).content(body);
        return mvc.perform(request);
    }

    private ResultActions decide(User manager, User target, String body) throws Exception {
        return send(manager, patch("/api/v1/companies/me/staff/" + target.getId() + "/decision"), body);
    }

    private String id(ResultActions result) throws Exception {
        return mapper.readTree(result.andReturn().getResponse().getContentAsString()).get("id").asText();
    }

    private User registerStaff(String code, String role, String email) throws Exception {
        mvc.perform(post("/api/v1/auth/register/staff").contentType(MediaType.APPLICATION_JSON)
                        .content(staffJson(code, role, email)))
                .andExpect(status().isCreated());
        return users.findByEmail(email).orElseThrow();
    }

    private static String staffJson(String code, String role, String email) {
        return "{\"inviteCode\":\"" + code + "\",\"targetRole\":\"" + role + "\",\"fullName\":\"Staff User\","
                + "\"email\":\"" + email + "\",\"password\":\"Password123!\"}";
    }

    private static String areaJson(String teamId, String lat, String lon, String radius) {
        return "{\"teamId\":\"" + teamId + "\",\"name\":\"Downtown\",\"zoneCode\":\"Z1\",\"centerLatitude\":" + lat
                + ",\"centerLongitude\":" + lon + ",\"coverageRadiusKm\":" + radius + "}";
    }

    private static String reportJson(String lat, UUID ownerId) {
        String photo = "https://test.supabase.co/storage/v1/object/public/cleanops-media/cleanops/reports/" + ownerId + "/before.jpg";
        return "{\"latitude\":" + lat + ",\"longitude\":31.2357,\"photoUrl\":\"" + photo + "\"}";
    }

    private User user(String email, Role role) {
        User u = new User();
        u.setFullName("Test User");
        u.setEmail(email);
        u.setRole(role);
        u.setAccountStatus(AccountStatus.ACTIVE);
        return users.save(u);
    }

    private Company approvedCompany(String name, String code) {
        User manager = user("manager@" + name + ".test", Role.COMPANY_MANAGER);

        CompanyApplication application = new CompanyApplication();
        application.setApplicantUser(manager);
        application.setCompanyName(name);
        application.setRegionName("Cairo");
        application.setContactEmail("info@" + name + ".test");
        application.setMaxOpsManagers(2);
        application.setMaxTeamMembers(5);
        application.setStatus(ApplicationStatus.APPROVED);
        applications.save(application);

        Company company = new Company();
        company.setApplication(application);
        company.setManager(manager);
        company.setName(name);
        company.setRegionName("Cairo");
        company.setContactEmail("info@" + name + ".test");
        company.setInviteCode(code);
        company.setMaxOpsManagers(2);
        company.setMaxTeamMembers(5);
        companies.save(company);

        manager.setCompany(company);
        users.save(manager);
        company.setManager(manager);
        return company;
    }
}
