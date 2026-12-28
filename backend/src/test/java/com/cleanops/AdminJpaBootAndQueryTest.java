package com.cleanops;

import static org.assertj.core.api.Assertions.assertThat;

import com.cleanops.model.*;
import com.cleanops.repository.*;
import jakarta.persistence.EntityManager;
import jakarta.persistence.EntityManagerFactory;
import java.math.BigDecimal;
import java.util.UUID;
import org.hibernate.Hibernate;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.data.domain.PageRequest;

@DataJpaTest
class AdminJpaBootAndQueryTest {
    @Autowired EntityManager entityManager;
    @Autowired EntityManagerFactory entityManagerFactory;
    @Autowired ReportRepository reports;
    @Autowired AssignmentRepository assignments;
    @Autowired AreaRepository areas;
    @Autowired ProofRepository proofs;
    @Autowired ApplicationRepository applications;
    @Autowired CompanyRepository companies;
    @Autowired TicketRepository tickets;
    @Autowired UserRepository users;
    @Autowired CategoryRepository categories;
    @Autowired CleaningTeamRepository cleaningTeams;

    @Test
    void bootsAllEntitiesAndExecutesCustomQueries() {
        assertThat(entityManagerFactory.getMetamodel().getEntities()).hasSize(13);
        UUID missing = UUID.randomUUID();

        assertThat(reports.findByIdForUpdate(missing)).isEmpty();
        assertThat(reports.findDetailed(missing)).isEmpty();
        assertThat(reports.findOwned(missing, missing)).isEmpty();
        assertThat(reports.findPendingAiWithImage(PageRequest.of(0, 10))).isEmpty();
        assertThat(reports.countByStatus(ReportStatus.RESOLVED)).isZero();
        assertThat(reports.countByStatusIn(java.util.List.of(ReportStatus.SUBMITTED,
                ReportStatus.PENDING_AI))).isZero();
        assertThat(assignments.findActiveAssignmentForMember(missing, missing,
                AssignmentStatus.CANCELLED)).isEmpty();
        assertThat(assignments.findByIdForUpdate(missing)).isEmpty();
        assertThat(areas.findActiveRoutingAreas()).isEmpty();
        assertThat(applications.findByIdForUpdate(missing)).isEmpty();
        assertThat(applications.countByStatus(ApplicationStatus.PENDING)).isZero();
        assertThat(companies.findByInviteCodeForUpdate("MISSING")).isEmpty();
        assertThat(cleaningTeams.countByCompany_IdAndActiveTrue(missing)).isZero();
        assertThat(tickets.findByIdForUpdate(missing)).isEmpty();
        assertThat(tickets.countByTicketTypeAndStatusIn(TicketType.GENERAL_APP_FEEDBACK,
                java.util.List.of(TicketStatus.OPEN))).isZero();

        assertThat(proofs.findByAssignment_IdOrderBySubmittedAtDesc(missing)).isEmpty();
        assertThat(proofs.findByReport_IdOrderBySubmittedAtAsc(missing)).isEmpty();
        assertThat(proofs.existsByAssignment_IdAndReviewStatus(missing,
                com.cleanops.model.ReviewStatus.PENDING)).isFalse();
        assertThat(users.countByRoleAndAccountStatus(Role.PLATFORM_ADMIN, AccountStatus.ACTIVE)).isZero();
        assertThat(categories.findByActiveTrueOrderByNameAsc()).isEmpty();
        assertThat(categories.findAllByOrderByNameAsc()).isEmpty();
    }

    @Test
    void eagerFetchesCompanyAndTeamForLoginAndStorageGrants() {
        User manager = new User();
        manager.setFullName("Mgr");
        manager.setEmail("mgr.eager@cleanops.test");
        manager.setRole(Role.COMPANY_MANAGER);
        manager.setAccountStatus(AccountStatus.ACTIVE);
        users.save(manager);

        CompanyApplication app = new CompanyApplication();
        app.setApplicantUser(manager);
        app.setCompanyName("Eager Co");
        app.setRegionName("Cairo");
        app.setContactEmail("info@eager.test");
        app.setMaxOpsManagers(2);
        app.setMaxTeamMembers(5);
        app.setStatus(ApplicationStatus.APPROVED);
        applications.save(app);

        Company company = new Company();
        company.setApplication(app);
        company.setManager(manager);
        company.setName("Eager Co");
        company.setRegionName("Cairo");
        company.setContactEmail("info@eager.test");
        company.setInviteCode("EAGER123");
        company.setMaxOpsManagers(2);
        company.setMaxTeamMembers(5);
        company.setActive(true);
        companies.save(company);

        User om = new User();
        om.setFullName("OM");
        om.setEmail("om.eager@cleanops.test");
        om.setRole(Role.OPERATIONS_MANAGER);
        om.setAccountStatus(AccountStatus.ACTIVE);
        om.setCompany(company);
        users.save(om);

        CleaningTeam team = new CleaningTeam();
        team.setCompany(company);
        team.setOperationsManager(om);
        team.setName("Eager Team");
        team.setActive(true);
        cleaningTeams.save(team);

        User member = new User();
        member.setFullName("Crew");
        member.setEmail("crew.eager@cleanops.test");
        member.setRole(Role.TEAM_MEMBER);
        member.setAccountStatus(AccountStatus.ACTIVE);
        member.setCompany(company);
        member.setTeam(team);
        users.save(member);

        Area area = new Area();
        area.setCompany(company);
        area.setTeam(team);
        area.setName("Eager Area");
        area.setCenterLatitude(30.0);
        area.setCenterLongitude(31.0);
        area.setCoverageRadiusKm(new BigDecimal("5"));
        area.setActive(true);
        areas.save(area);

        Location loc = new Location();
        loc.setArea(area);
        loc.setLatitude(30.0);
        loc.setLongitude(31.0);
        entityManager.persist(loc);

        Image img = new Image();
        img.setPhotoUrl("https://test.supabase.co/storage/v1/object/public/cleanops-media/a.jpg");
        entityManager.persist(img);

        Report report = new Report();
        report.setCitizen(member);
        report.setLocation(loc);
        report.setImage(img);
        report.setStatus(ReportStatus.IN_PROGRESS);
        reports.save(report);

        Assignment assignment = new Assignment();
        assignment.setReport(report);
        assignment.setTeam(team);
        assignment.setOperationsManager(om);
        assignment.setStatus(AssignmentStatus.IN_PROGRESS);
        assignments.save(assignment);

        entityManager.flush();
        entityManager.clear();

        User loadedUser = users.findByEmail("crew.eager@cleanops.test").orElseThrow();
        assertThat(Hibernate.isInitialized(loadedUser.getCompany())).isTrue();
        assertThat(Hibernate.isInitialized(loadedUser.getTeam())).isTrue();

        entityManager.clear();

        Assignment loadedAssignment = assignments
                .findActiveAssignmentForMember(assignment.getId(), member.getId(), AssignmentStatus.CANCELLED)
                .orElseThrow();
        assertThat(Hibernate.isInitialized(loadedAssignment.getTeam())).isTrue();
        assertThat(Hibernate.isInitialized(loadedAssignment.getTeam().getCompany())).isTrue();
    }
}
