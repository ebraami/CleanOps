package com.cleanops;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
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
import org.springframework.test.context.TestPropertySource;
import com.cleanops.ai.AiVerifyCleanupClient;

@WebMvcTest(AssignmentController.class)
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
@TestPropertySource(properties={"supabase.url=https://abc.supabase.co", "supabase.storage-bucket=proofs"})
class AssignmentControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean AssignmentRepository assignments;
    @MockBean ProofRepository proofs;
    @MockBean ReportRepository reports;
    @MockBean UserRepository users;
    @MockBean CleaningTeamRepository teams;
    @MockBean AreaRepository areas;
    @MockBean AiVerifyCleanupClient verifyCleanupClient;
    @MockBean org.springframework.transaction.PlatformTransactionManager txManager;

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

    @Test void dispatchSkipsOlderInactivePairedTeam() throws Exception {
        UUID managerId=UUID.randomUUID(), reportId=UUID.randomUUID(); User manager=stubUser(managerId,Role.OPERATIONS_MANAGER);
        CleaningTeam inactive=team(manager,UUID.randomUUID(),"Old inactive team"); inactive.setActive(false);
        CleaningTeam active=team(manager,UUID.randomUUID(),"Current active team");
        when(teams.findAll()).thenReturn(List.of(inactive,active));
        Company company=new Company(); company.setActive(true);
        Area area=new Area(); area.setTeam(active); area.setCompany(company); area.setActive(true);
        Location location=new Location(); location.setArea(area); location.setLatitude(30d); location.setLongitude(31d);
        Image image=new Image(); image.setPhotoUrl("https://example.test/before.jpg");
        Report report=new Report(); ReflectionTestUtils.setField(report,"id",reportId); report.setLocation(location); report.setImage(image); report.setStatus(ReportStatus.ANALYZED);
        when(reports.findByIdForUpdate(reportId)).thenReturn(Optional.of(report));
        when(assignments.existsByReport_IdAndStatusIn(eq(reportId),any())).thenReturn(false);
        when(assignments.save(any(Assignment.class))).thenAnswer(i->{Assignment a=i.getArgument(0);ReflectionTestUtils.setField(a,"id",UUID.randomUUID());return a;});
        when(proofs.findByAssignment_IdOrderBySubmittedAtDesc(any())).thenReturn(List.of());

        mvc.perform(post("/api/v1/assignments").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"reportId\":\""+reportId+"\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.teamId").value(active.getId().toString()))
                .andExpect(jsonPath("$.teamName").value("Current active team"));
    }

    @Test void operationsManagerCannotDispatchReportOutsidePairedTeamArea() throws Exception {
        UUID managerId=UUID.randomUUID(), reportId=UUID.randomUUID(); User manager=stubUser(managerId,Role.OPERATIONS_MANAGER);
        CleaningTeam paired=team(manager,UUID.randomUUID(),"Paired"); when(teams.findAll()).thenReturn(List.of(paired));
        CleaningTeam otherTeam=team(new User(),UUID.randomUUID(),"Other"); Company company=new Company(); company.setActive(true);
        Area area=new Area(); area.setActive(true); area.setTeam(otherTeam); area.setCompany(company);
        Location location=new Location(); location.setArea(area); location.setLatitude(30d); location.setLongitude(31d);
        Report report=new Report(); ReflectionTestUtils.setField(report,"id",reportId); report.setLocation(location); report.setStatus(ReportStatus.ANALYZED);
        when(reports.findByIdForUpdate(reportId)).thenReturn(Optional.of(report));
        mvc.perform(post("/api/v1/assignments").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"reportId\":\""+reportId+"\"}"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void assignedTeamMemberStartsWorkAndReportMovesInProgress() throws Exception {
        UUID memberId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User member=stubUser(memberId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(member); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.ASSIGNED);
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        when(assignments.save(any(Assignment.class))).thenAnswer(i->i.getArgument(0));
        when(proofs.findByAssignment_IdOrderBySubmittedAtDesc(assignmentId)).thenReturn(List.of());
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/start").header("Authorization",token(memberId,Role.TEAM_MEMBER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("IN_PROGRESS"))
                .andExpect(jsonPath("$.startedAt").isNotEmpty());
        org.junit.jupiter.api.Assertions.assertEquals(ReportStatus.IN_PROGRESS,a.getReport().getStatus());
    }

    @Test void teamMemberQueueShowsOnlyTheirTeamAssignments() throws Exception {
        UUID memberId=UUID.randomUUID();User member=stubUser(memberId,Role.TEAM_MEMBER);Assignment a=assignmentFixture(member);
        UUID teamId=a.getTeam().getId();ReflectionTestUtils.setField(a,"id",UUID.randomUUID());a.setStatus(AssignmentStatus.IN_PROGRESS);
        when(assignments.findByTeam_IdOrderByAssignedAtDesc(teamId)).thenReturn(List.of(a));
        when(proofs.findByAssignment_IdOrderBySubmittedAtDesc(a.getId())).thenReturn(List.of());
        mvc.perform(get("/api/v1/assignments?status=IN_PROGRESS").header("Authorization",token(memberId,Role.TEAM_MEMBER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$",org.hamcrest.Matchers.hasSize(1)))
                .andExpect(jsonPath("$[0].status").value("IN_PROGRESS"))
                .andExpect(jsonPath("$[0].teamId").value(teamId.toString()))
                .andExpect(jsonPath("$[0].teamName").value("Team"))
                .andExpect(jsonPath("$[0].report.beforePhotoUrl").value("https://example.test/before.jpg"));
        verify(assignments).findByTeam_IdOrderByAssignedAtDesc(teamId);
    }

    @Test void assignmentDetailReturnsMobileContractFieldsAndLatestProof() throws Exception {
        UUID memberId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User member=stubUser(memberId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(member); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.PENDING_REVIEW);
        a.setInstructions("Wear gloves");
        Category category=new Category(); category.setName("Illegal dumping"); a.getReport().setCategory(category);
        a.getReport().setSeverityLevel(SeverityLevel.MEDIUM); a.getReport().setSeverityScore(java.math.BigDecimal.valueOf(5.6));
        a.getReport().setPriority(Priority.HIGH);
        UUID proofId=UUID.randomUUID(); Proof proof=new Proof(); ReflectionTestUtils.setField(proof,"id",proofId);
        proof.setAssignment(a); proof.setPhotoUrl("https://abc.supabase.co/storage/v1/object/public/proofs/after.jpg");
        proof.setCompletionNotes("Cleared bags"); proof.setReviewStatus(ReviewStatus.PENDING);
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(proofs.findByAssignment_IdOrderBySubmittedAtDesc(assignmentId)).thenReturn(List.of(proof));

        mvc.perform(get("/api/v1/assignments/"+assignmentId).header("Authorization",token(memberId,Role.TEAM_MEMBER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(assignmentId.toString()))
                .andExpect(jsonPath("$.teamId").value(a.getTeam().getId().toString()))
                .andExpect(jsonPath("$.teamName").value("Team"))
                .andExpect(jsonPath("$.report.id").value(a.getReport().getId().toString()))
                .andExpect(jsonPath("$.report.beforePhotoUrl").value("https://example.test/before.jpg"))
                .andExpect(jsonPath("$.report.categoryName").value("Illegal dumping"))
                .andExpect(jsonPath("$.report.addressText").value("12 Main Street"))
                .andExpect(jsonPath("$.report.areaName").value("Area"))
                .andExpect(jsonPath("$.report.latitude").value(30.0))
                .andExpect(jsonPath("$.report.longitude").value(31.0))
                .andExpect(jsonPath("$.report.severityLevel").value("MEDIUM"))
                .andExpect(jsonPath("$.report.severityScore").value(5.6))
                .andExpect(jsonPath("$.report.priority").value("HIGH"))
                .andExpect(jsonPath("$.proof.id").value(proofId.toString()))
                .andExpect(jsonPath("$.proof.completionNotes").value("Cleared bags"))
                .andExpect(jsonPath("$.proof.photoUrl").value("https://abc.supabase.co/storage/v1/object/public/proofs/after.jpg"))
                .andExpect(jsonPath("$.proof.reviewNotes").value(org.hamcrest.Matchers.nullValue()))
                .andExpect(jsonPath("$.proof.submittedAt").isNotEmpty())
                .andExpect(jsonPath("$.proof.reviewedAt").value(org.hamcrest.Matchers.nullValue()))
                .andExpect(jsonPath("$.proofs[0].reviewStatus").value("PENDING"));
    }

    @Test void assignmentDetailRejectsAnotherTeamsMember() throws Exception {
        UUID ownerId=UUID.randomUUID(), otherId=UUID.randomUUID(), assignmentId=UUID.randomUUID();
        User owner=stubUser(ownerId,Role.TEAM_MEMBER), other=stubUser(otherId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(owner); ReflectionTestUtils.setField(a,"id",assignmentId);
        other.setTeam(assignmentFixture(other).getTeam());
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));

        mvc.perform(get("/api/v1/assignments/"+assignmentId).header("Authorization",token(otherId,Role.TEAM_MEMBER)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void operationsManagerCanReadOnlyAssignmentsForPairedTeam() throws Exception {
        UUID managerId=UUID.randomUUID(), otherManagerId=UUID.randomUUID(), assignmentId=UUID.randomUUID();
        User manager=stubUser(managerId,Role.OPERATIONS_MANAGER); User other=stubUser(otherManagerId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(manager); ReflectionTestUtils.setField(a,"id",assignmentId);
        when(teams.findAll()).thenReturn(List.of(a.getTeam())); when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(assignments.findByTeam_IdOrderByAssignedAtDesc(a.getTeam().getId())).thenReturn(List.of(a));
        when(proofs.findByAssignment_IdOrderBySubmittedAtDesc(assignmentId)).thenReturn(List.of());

        mvc.perform(get("/api/v1/assignments").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].teamId").value(a.getTeam().getId().toString()));
        mvc.perform(get("/api/v1/assignments/"+assignmentId).header("Authorization",token(managerId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.teamId").value(a.getTeam().getId().toString()));
        mvc.perform(get("/api/v1/assignments/"+assignmentId).header("Authorization",token(otherManagerId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void teamMemberCannotStartAnotherTeamsAssignment() throws Exception {
        UUID ownerId=UUID.randomUUID(), otherId=UUID.randomUUID(), assignmentId=UUID.randomUUID();
        User owner=stubUser(ownerId,Role.TEAM_MEMBER); stubUser(otherId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(owner); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.ASSIGNED);
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/start").header("Authorization",token(otherId,Role.TEAM_MEMBER)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void operationsManagerCannotCancelAnotherManagersAssignment() throws Exception {
        UUID ownerId=UUID.randomUUID(), otherId=UUID.randomUUID(), assignmentId=UUID.randomUUID();
        User owner=stubUser(ownerId,Role.OPERATIONS_MANAGER), other=stubUser(otherId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(owner); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.ASSIGNED);
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/cancel").header("Authorization",token(otherId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void cancelReroutesToNearestOtherActiveArea() throws Exception {
        UUID managerId=UUID.randomUUID(),assignmentId=UUID.randomUUID();User manager=stubUser(managerId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(manager);ReflectionTestUtils.setField(a,"id",assignmentId);a.setStatus(AssignmentStatus.ASSIGNED);
        Area backup=new Area();backup.setName("Backup Area");backup.setActive(true);backup.setCenterLatitude(30.0);backup.setCenterLongitude(31.0);backup.setCoverageRadiusKm(java.math.BigDecimal.valueOf(5));
        Company company=new Company();company.setActive(true);backup.setCompany(company);
        CleaningTeam backupTeam=new CleaningTeam();ReflectionTestUtils.setField(backupTeam,"id",UUID.randomUUID());backupTeam.setName("Backup Team");backupTeam.setActive(true);backupTeam.setCompany(company);backup.setTeam(backupTeam);
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.save(any(Assignment.class))).thenAnswer(i->i.getArgument(0));when(areas.findAll()).thenReturn(List.of(backup));
        when(proofs.findByAssignment_IdOrderBySubmittedAtDesc(assignmentId)).thenReturn(List.of());
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/cancel").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED"))
                .andExpect(jsonPath("$.report.location.areaName").value("Backup Area"));
        org.junit.jupiter.api.Assertions.assertEquals(backup,a.getReport().getLocation().getArea());
        org.junit.jupiter.api.Assertions.assertEquals(ReportStatus.PENDING_AI,a.getReport().getStatus());
    }

    @Test void teamMemberSubmitsSupabaseProofAndMovesReportToReview() throws Exception {
        UUID memberId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User member=stubUser(memberId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(member); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.IN_PROGRESS);
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        when(proofs.existsByAssignment_IdAndReviewStatus(assignmentId,ReviewStatus.PENDING)).thenReturn(false);
        when(proofs.save(any(Proof.class))).thenAnswer(i->{Proof p=i.getArgument(0);ReflectionTestUtils.setField(p,"id",UUID.randomUUID());return p;});
        when(assignments.save(any(Assignment.class))).thenAnswer(i->i.getArgument(0));
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/proofs").header("Authorization",token(memberId,Role.TEAM_MEMBER))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"photoUrl\":\"https://abc.supabase.co/storage/v1/object/public/proofs/cleanops/proofs/"+assignmentId+"/after.jpg\",\"completionNotes\":\"Done\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.reviewStatus").value("PENDING"));
        org.junit.jupiter.api.Assertions.assertEquals(AssignmentStatus.PENDING_REVIEW,a.getStatus());
        org.junit.jupiter.api.Assertions.assertEquals(ReportStatus.PENDING_REVIEW,a.getReport().getStatus());
    }

    @Test void operationsManagerApprovesProofAndCompletesAssignmentAndReport() throws Exception {
        UUID managerId=UUID.randomUUID(), assignmentId=UUID.randomUUID(), proofId=UUID.randomUUID(); User manager=stubUser(managerId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(manager); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.PENDING_REVIEW);
        Proof p=new Proof(); p.setAssignment(a); p.setReviewStatus(ReviewStatus.PENDING); ReflectionTestUtils.setField(p,"id",proofId);
        when(proofs.findById(proofId)).thenReturn(Optional.of(p));
        when(teams.findAll()).thenReturn(List.of(a.getTeam()));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        when(assignments.save(any(Assignment.class))).thenAnswer(i->i.getArgument(0)); when(proofs.save(any(Proof.class))).thenAnswer(i->i.getArgument(0));
        mvc.perform(post("/api/v1/proofs/"+proofId+"/review").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"approved\":true}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.reviewStatus").value("APPROVED"))
                .andExpect(jsonPath("$.reviewedAt").isNotEmpty());
        org.junit.jupiter.api.Assertions.assertEquals(AssignmentStatus.COMPLETED,a.getStatus());
        org.junit.jupiter.api.Assertions.assertEquals(ReportStatus.RESOLVED,a.getReport().getStatus());
    }

    @Test void operationsManagerRejectsProofBackToRework() throws Exception {
        UUID managerId=UUID.randomUUID(), assignmentId=UUID.randomUUID(), proofId=UUID.randomUUID(); User manager=stubUser(managerId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(manager); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.PENDING_REVIEW);
        Proof p=new Proof(); p.setAssignment(a); p.setReviewStatus(ReviewStatus.PENDING); ReflectionTestUtils.setField(p,"id",proofId);
        when(proofs.findById(proofId)).thenReturn(Optional.of(p));
        when(teams.findAll()).thenReturn(List.of(a.getTeam()));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        when(assignments.save(any(Assignment.class))).thenAnswer(i->i.getArgument(0)); when(proofs.save(any(Proof.class))).thenAnswer(i->i.getArgument(0));
        mvc.perform(post("/api/v1/proofs/"+proofId+"/review").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"approved\":false,\"reviewNotes\":\"Please retake\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.reviewStatus").value("REJECTED"));
        org.junit.jupiter.api.Assertions.assertEquals(AssignmentStatus.IN_PROGRESS,a.getStatus());
        org.junit.jupiter.api.Assertions.assertEquals(ReportStatus.IN_PROGRESS,a.getReport().getStatus());
    }

    @Test void cancelExcludesEveryPreviouslyCancelledTeamAndReroutes() throws Exception {
        UUID managerId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User manager=stubUser(managerId,Role.OPERATIONS_MANAGER);
        Assignment current=assignmentFixture(manager); ReflectionTestUtils.setField(current,"id",assignmentId); current.setStatus(AssignmentStatus.ASSIGNED);
        Assignment prior=new Assignment(); prior.setTeam(current.getTeam()); prior.setStatus(AssignmentStatus.CANCELLED);
        Area backup=backupArea("Fallback",30.0,31.0,UUID.randomUUID());
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(current));
        when(reports.findByIdForUpdate(current.getReport().getId())).thenReturn(Optional.of(current.getReport()));
        when(assignments.findByReport_IdAndStatus(current.getReport().getId(),AssignmentStatus.CANCELLED)).thenReturn(List.of(prior,current));
        when(assignments.save(any(Assignment.class))).thenAnswer(i->i.getArgument(0)); when(areas.findAll()).thenReturn(List.of(backup));
        when(proofs.findByAssignment_IdOrderBySubmittedAtDesc(assignmentId)).thenReturn(List.of());
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/cancel").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.report.location.areaName").value("Fallback"));
    }

    @Test void cancelReturns409WhenNoEligibleBackupExists() throws Exception {
        UUID managerId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User manager=stubUser(managerId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(manager); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.ASSIGNED);
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a)); when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByReport_IdAndStatus(a.getReport().getId(),AssignmentStatus.CANCELLED)).thenReturn(List.of(a));
        when(assignments.save(any(Assignment.class))).thenAnswer(i->i.getArgument(0)); when(areas.findAll()).thenReturn(List.of());
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/cancel").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
    }

    @Test void proofSubmissionRejectsDuplicatePendingProof() throws Exception {
        UUID memberId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User member=stubUser(memberId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(member); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.IN_PROGRESS);
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a)); when(proofs.existsByAssignment_IdAndReviewStatus(assignmentId,ReviewStatus.PENDING)).thenReturn(true);
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/proofs").header("Authorization",token(memberId,Role.TEAM_MEMBER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"photoUrl\":\"https://abc.supabase.co/storage/v1/object/public/proofs/cleanops/proofs/"+assignmentId+"/after.jpg\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("STATE_CONFLICT"));
    }

    @Test void proofSubmissionRejectsUrlOutsideConfiguredProjectAndBucket() throws Exception {
        UUID memberId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User member=stubUser(memberId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(member); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.IN_PROGRESS);
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a)); when(proofs.existsByAssignment_IdAndReviewStatus(assignmentId,ReviewStatus.PENDING)).thenReturn(false);
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/proofs").header("Authorization",token(memberId,Role.TEAM_MEMBER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"photoUrl\":\"https://evil.supabase.co/storage/v1/object/public/proofs/cleanops/proofs/"+assignmentId+"/after.jpg\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test void proofSubmissionRejectsPathTraversalUrls() throws Exception {
        UUID memberId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User member=stubUser(memberId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(member); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.IN_PROGRESS);
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a)); when(proofs.existsByAssignment_IdAndReviewStatus(assignmentId,ReviewStatus.PENDING)).thenReturn(false);
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/proofs").header("Authorization",token(memberId,Role.TEAM_MEMBER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"photoUrl\":\"https://abc.supabase.co/storage/v1/object/public/proofs/../secret.jpg\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/proofs").header("Authorization",token(memberId,Role.TEAM_MEMBER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"photoUrl\":\"https://abc.supabase.co/storage/v1/object/public/proofs/%2e%2e/secret.jpg\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/proofs").header("Authorization",token(memberId,Role.TEAM_MEMBER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"photoUrl\":\"https://abc.supabase.co/storage/v1/object/public/proofs/cleanops/proofs/"+UUID.randomUUID()+"/after.jpg\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test void cancelClearsPartialAiFieldsBeforeRevertingToPendingAi() throws Exception {
        UUID managerId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User manager=stubUser(managerId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(manager); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.ASSIGNED);
        a.getReport().setSeverityScore(java.math.BigDecimal.valueOf(7.5));
        Area backup=backupArea("Backup Partial",30.0,31.0,UUID.randomUUID());
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByReport_IdAndStatus(a.getReport().getId(),AssignmentStatus.CANCELLED)).thenReturn(List.of());
        when(assignments.save(any(Assignment.class))).thenAnswer(i->i.getArgument(0));
        when(areas.findAll()).thenReturn(List.of(backup));
        when(proofs.findByAssignment_IdOrderBySubmittedAtDesc(assignmentId)).thenReturn(List.of());
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/cancel").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("CANCELLED"));
        org.junit.jupiter.api.Assertions.assertEquals(ReportStatus.PENDING_AI,a.getReport().getStatus());
        org.junit.jupiter.api.Assertions.assertNull(a.getReport().getSeverityScore());
    }

    @Test void teamMemberCannotSubmitProofForAnotherTeamsAssignment() throws Exception {
        UUID ownerId=UUID.randomUUID(), otherId=UUID.randomUUID(), assignmentId=UUID.randomUUID();
        User owner=stubUser(ownerId,Role.TEAM_MEMBER); stubUser(otherId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(owner); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.IN_PROGRESS);
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/proofs").header("Authorization",token(otherId,Role.TEAM_MEMBER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"photoUrl\":\"https://abc.supabase.co/storage/v1/object/public/proofs/cleanops/proofs/"+assignmentId+"/after.jpg\"}"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void operationsManagerCannotReviewAnotherManagersProof() throws Exception {
        UUID ownerId=UUID.randomUUID(), otherId=UUID.randomUUID(), assignmentId=UUID.randomUUID(), proofId=UUID.randomUUID();
        User owner=stubUser(ownerId,Role.OPERATIONS_MANAGER); stubUser(otherId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(owner); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.PENDING_REVIEW);
        Proof proof=new Proof(); ReflectionTestUtils.setField(proof,"id",proofId); proof.setAssignment(a); proof.setReviewStatus(ReviewStatus.PENDING);
        when(proofs.findById(proofId)).thenReturn(Optional.of(proof));
        when(teams.findAll()).thenReturn(List.of(a.getTeam()));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        mvc.perform(post("/api/v1/proofs/"+proofId+"/review").header("Authorization",token(otherId,Role.OPERATIONS_MANAGER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"decision\":\"APPROVED\"}"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void operationsManagerCannotReviewProofForInactiveTeam() throws Exception {
        UUID ownerId=UUID.randomUUID(), assignmentId=UUID.randomUUID(), proofId=UUID.randomUUID();
        User owner=stubUser(ownerId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(owner); a.getTeam().setActive(false); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.PENDING_REVIEW);
        Proof proof=new Proof(); ReflectionTestUtils.setField(proof,"id",proofId); proof.setAssignment(a); proof.setReviewStatus(ReviewStatus.PENDING);
        when(proofs.findById(proofId)).thenReturn(Optional.of(proof));
        when(teams.findAll()).thenReturn(List.of(a.getTeam()));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        mvc.perform(post("/api/v1/proofs/"+proofId+"/review").header("Authorization",token(ownerId,Role.OPERATIONS_MANAGER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"decision\":\"APPROVED\"}"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test void rejectionRequiresNotesAndDecisionContractWorks() throws Exception {
        UUID managerId=UUID.randomUUID(), assignmentId=UUID.randomUUID(), proofId=UUID.randomUUID(); User manager=stubUser(managerId,Role.OPERATIONS_MANAGER);
        Assignment a=assignmentFixture(manager); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.PENDING_REVIEW);
        Proof p=new Proof(); p.setAssignment(a); p.setReviewStatus(ReviewStatus.PENDING); ReflectionTestUtils.setField(p,"id",proofId);
        when(proofs.findById(proofId)).thenReturn(Optional.of(p));
        when(teams.findAll()).thenReturn(List.of(a.getTeam()));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        mvc.perform(post("/api/v1/proofs/"+proofId+"/review").header("Authorization",token(managerId,Role.OPERATIONS_MANAGER)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"decision\":\"REJECTED\",\"reviewNotes\":\" \"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test void proofSubmissionIncludesAiAuditWhenAvailable() throws Exception {
        UUID memberId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User member=stubUser(memberId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(member); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.IN_PROGRESS);
        String after="https://abc.supabase.co/storage/v1/object/public/proofs/cleanops/proofs/"+assignmentId+"/after.jpg";
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        when(proofs.save(any(Proof.class))).thenAnswer(i->i.getArgument(0));
        when(verifyCleanupClient.verify("https://example.test/before.jpg",after)).thenReturn(Optional.of(
                new AiVerifyCleanupClient.Verdict(true,false,java.math.BigDecimal.ZERO,"Cleared",false)));

        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/proofs").header("Authorization",token(memberId,Role.TEAM_MEMBER))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"photoUrl\":\""+after+"\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.aiCleared").value(true))
                .andExpect(jsonPath("$.aiDuplicateSuspect").value(false))
                .andExpect(jsonPath("$.aiAuditSummary").value("Cleared"));
    }

    @Test void proofSubmissionFailsOpenWhenAiAuditUnavailable() throws Exception {
        UUID memberId=UUID.randomUUID(), assignmentId=UUID.randomUUID(); User member=stubUser(memberId,Role.TEAM_MEMBER);
        Assignment a=assignmentFixture(member); ReflectionTestUtils.setField(a,"id",assignmentId); a.setStatus(AssignmentStatus.IN_PROGRESS);
        String after="https://abc.supabase.co/storage/v1/object/public/proofs/cleanops/proofs/"+assignmentId+"/after.jpg";
        when(assignments.findById(assignmentId)).thenReturn(Optional.of(a));
        when(reports.findByIdForUpdate(a.getReport().getId())).thenReturn(Optional.of(a.getReport()));
        when(assignments.findByIdForUpdate(assignmentId)).thenReturn(Optional.of(a));
        when(proofs.save(any(Proof.class))).thenAnswer(i->i.getArgument(0));
        when(verifyCleanupClient.verify("https://example.test/before.jpg",after)).thenReturn(Optional.empty());

        mvc.perform(post("/api/v1/assignments/"+assignmentId+"/proofs").header("Authorization",token(memberId,Role.TEAM_MEMBER))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"photoUrl\":\""+after+"\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.aiCleared").doesNotExist())
                .andExpect(jsonPath("$.reviewStatus").value("PENDING"));
    }

    private Area backupArea(String name,double lat,double lon,UUID teamId) {
        Company company=new Company();company.setActive(true);CleaningTeam team=new CleaningTeam();ReflectionTestUtils.setField(team,"id",teamId);team.setActive(true);team.setCompany(company);
        Area area=new Area();ReflectionTestUtils.setField(area,"id",UUID.randomUUID());area.setName(name);area.setZoneCode("Z");area.setTeam(team);area.setCompany(company);area.setActive(true);
        area.setCenterLatitude(lat);area.setCenterLongitude(lon);area.setCoverageRadiusKm(java.math.BigDecimal.valueOf(5));return area;
    }

    private CleaningTeam team(User manager,UUID id,String name) {
        CleaningTeam team=new CleaningTeam(); ReflectionTestUtils.setField(team,"id",id); team.setName(name); team.setActive(true); team.setOperationsManager(manager); return team;
    }

    private User stubUser(UUID id,Role role) { User u=new User();ReflectionTestUtils.setField(u,"id",id);u.setRole(role);u.setAccountStatus(AccountStatus.ACTIVE);when(users.findById(id)).thenReturn(Optional.of(u));return u; }
    private String token(UUID id,Role role) { return "Bearer "+jwt.generateToken(id,role.name(),AccountStatus.ACTIVE.name(),null,null); }
    private Assignment assignmentFixture(User actor) {
        User manager=actor.getRole()==Role.OPERATIONS_MANAGER?actor:new User();
        CleaningTeam team=new CleaningTeam();ReflectionTestUtils.setField(team,"id",UUID.randomUUID());team.setName("Team");team.setActive(true);team.setOperationsManager(manager);
        if(actor.getRole()==Role.TEAM_MEMBER)actor.setTeam(team);
        Company company=new Company();company.setActive(true);
        Area area=new Area();area.setName("Area");area.setTeam(team);area.setCompany(company);area.setActive(true);
        Location location=new Location();location.setArea(area);location.setLatitude(30.0);location.setLongitude(31.0);
        Image image=new Image();image.setPhotoUrl("https://example.test/before.jpg");
        location.setAddressText("12 Main Street");
        Report report=new Report();ReflectionTestUtils.setField(report,"id",UUID.randomUUID());report.setLocation(location);report.setImage(image);report.setStatus(ReportStatus.IN_PROGRESS);
        Assignment a=new Assignment();a.setReport(report);a.setTeam(team);a.setOperationsManager(manager);return a;
    }
}
