package com.cleanops;

import static org.assertj.core.api.Assertions.assertThat;

import com.cleanops.model.AssignmentStatus;
import com.cleanops.model.Role;
import com.cleanops.repository.*;
import jakarta.persistence.EntityManagerFactory;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.orm.jpa.DataJpaTest;
import org.springframework.data.domain.PageRequest;
import org.springframework.transaction.annotation.Transactional;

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

    @Test
    void bootsAllEntitiesAndExecutesCustomQueries() {
        assertThat(entityManagerFactory.getMetamodel().getEntities()).hasSize(12);
        UUID missing = UUID.randomUUID();

        assertThat(reports.findByIdForUpdate(missing)).isEmpty();
        assertThat(reports.findDetailed(missing)).isEmpty();
        assertThat(reports.findOwned(missing, missing)).isEmpty();
        assertThat(reports.findPendingAiWithImage(PageRequest.of(0, 10))).isEmpty();
        assertThat(assignments.findActiveAssignmentForMember(missing, missing,
                AssignmentStatus.CANCELLED)).isEmpty();
        assertThat(assignments.findByIdForUpdate(missing)).isEmpty();
        assertThat(areas.findActiveRoutingAreas()).isEmpty();
        assertThat(applications.findByIdForUpdate(missing)).isEmpty();
        assertThat(companies.findByInviteCodeForUpdate("MISSING")).isEmpty();
        assertThat(tickets.findByIdForUpdate(missing)).isEmpty();

        assertThat(proofs.findByAssignment_IdOrderBySubmittedAtDesc(missing)).isEmpty();
        assertThat(proofs.findByReport_IdOrderBySubmittedAtAsc(missing)).isEmpty();
        assertThat(proofs.existsByAssignment_IdAndReviewStatus(missing,
                com.cleanops.model.ReviewStatus.PENDING)).isFalse();
        assertThat(users.countByRole(Role.PLATFORM_ADMIN)).isZero();
        assertThat(categories.findByActiveTrueOrderByNameAsc()).isEmpty();
    }
}
