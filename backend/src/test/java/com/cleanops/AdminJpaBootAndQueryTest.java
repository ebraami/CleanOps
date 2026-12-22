package com.cleanops;

import static org.assertj.core.api.Assertions.assertThat;

import com.cleanops.model.AssignmentStatus;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.ApplicationStatus;
import com.cleanops.model.ReportStatus;
import com.cleanops.model.Role;
import com.cleanops.model.TicketStatus;
import com.cleanops.model.TicketType;
import com.cleanops.repository.*;
import jakarta.persistence.EntityManagerFactory;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.data.domain.PageRequest;

@DataJpaTest
class AdminJpaBootAndQueryTest {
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
        assertThat(entityManagerFactory.getMetamodel().getEntities()).hasSize(12);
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
}
