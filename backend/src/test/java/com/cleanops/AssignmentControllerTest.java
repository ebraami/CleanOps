package com.cleanops;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.config.SecurityConfig;
import com.cleanops.controller.AssignmentController;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.*;
import com.cleanops.repository.*;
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

@WebMvcTest(AssignmentController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
class AssignmentControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean AssignmentRepository assignments;
    @MockBean ProofRepository proofs;
    @MockBean ReportRepository reports;
    @MockBean UserRepository users;
    @MockBean CleaningTeamRepository teams;
    @MockBean AreaRepository areas;

    @Test void operationsManagerDispatchesReportToOwnActiveTeam() throws Exception {
        UUID managerId=UUID.randomUUID(), reportId=UUID.randomUUID(), teamId=UUID.randomUUID(), areaId=UUID.randomUUID();
        User manager=new User(); ReflectionTestUtils.setField(manager,"id",managerId); manager.setRole(Role.OPERATIONS_MANAGER); manager.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(managerId)).thenReturn(Optional.of(manager));
        CleaningTeam team=new CleaningTeam(); ReflectionTestUtils.setField(team,"id",teamId); team.setOperationsManager(manager); team.setActive(true); team.setName("Team A");
        when(teams.findAll()).thenReturn(List.of(team));
        Company company=new Company(); company.setActive(true);
        Area area=new Area(); ReflectionTestUtils.setField(area,"id",areaId); area.setTeam(team); area.setCompany(company); area.setActive(true); area.setName("Area A");
        Location location=new Location(); location.setArea(area); location.setLatitude(30.0); location.setLongitude(31.0);
        Image image=new Image(); image.setPhotoUrl("https://example.test/before.jpg");
        Report report=new Report(); ReflectionTestUtils.setField(report,"id",reportId); report.setStatus(ReportStatus.ANALYZED); report.setLocation(location); report.setImage(image);
        when(reports.findByIdForUpdate(reportId)).thenReturn(Optional.of(report));
        when(assignments.existsByReport_IdAndStatusIn(eq(reportId),any())).thenReturn(false);
        when(assignments.save(any(Assignment.class))).thenAnswer(i->{ Assignment a=i.getArgument(0); ReflectionTestUtils.setField(a,"id",UUID.randomUUID()); return a; });
        when(proofs.findByAssignment_IdOrderBySubmittedAtDesc(any())).thenReturn(List.of());
        String token="Bearer "+jwt.generateToken(managerId,Role.OPERATIONS_MANAGER.name(),AccountStatus.ACTIVE.name(),null,null);

        mvc.perform(post("/api/v1/assignments").header("Authorization",token).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reportId\":\""+reportId+"\",\"instructions\":\"Bring bags\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("ASSIGNED"))
                .andExpect(jsonPath("$.team.name").value("Team A"))
                .andExpect(jsonPath("$.report.beforePhotoUrl").value("https://example.test/before.jpg"));
        org.junit.jupiter.api.Assertions.assertEquals(ReportStatus.ASSIGNED,report.getStatus());
    }
}
