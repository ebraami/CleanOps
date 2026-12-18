package com.cleanops.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.cleanops.model.AccountStatus;
import com.cleanops.model.ReportStatus;
import com.cleanops.model.Role;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CategoryRepository;
import com.cleanops.repository.CleaningTeamRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.ReportRepository;
import com.cleanops.repository.TicketRepository;
import com.cleanops.repository.UserRepository;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class AdminServiceStatsTest {
    @Mock CompanyRepository companies;
    @Mock UserRepository users;
    @Mock ApplicationRepository applications;
    @Mock ReportRepository reports;
    @Mock CategoryRepository categories;
    @Mock TicketRepository tickets;
    @Mock CleaningTeamRepository teams;
    @InjectMocks AdminService service;

    @Test
    void statsExcludeCancelledReportsCountOnlyActiveUsersAndIncludePendingAiBacklog() {
        when(reports.countByStatusIn(anyCollection())).thenReturn(6L, 4L);
        when(reports.countByStatus(ReportStatus.RESOLVED)).thenReturn(1L);
        when(reports.countByStatus(ReportStatus.PENDING_AI)).thenReturn(2L);

        var stats = service.stats();

        assertThat(stats.totalReports()).isEqualTo(6L);
        assertThat(stats.openBacklogCount()).isEqualTo(4L);
        assertThat(stats.pendingAiReports()).isEqualTo(2L);
        assertThat(stats.resolutionRatePct()).isEqualTo(16.67);
        verify(reports).countByStatusIn(org.mockito.ArgumentMatchers.argThat(statuses ->
                statuses.size() == ReportStatus.values().length - 1
                        && !statuses.contains(ReportStatus.CANCELLED)));
        verify(reports).countByStatusIn(List.of(ReportStatus.SUBMITTED, ReportStatus.ANALYZED,
                ReportStatus.PENDING_AI, ReportStatus.ASSIGNED, ReportStatus.IN_PROGRESS,
                ReportStatus.PENDING_REVIEW, ReportStatus.REOPENED));
        verify(users).countByRoleAndAccountStatus(Role.CITIZEN, AccountStatus.ACTIVE);
        verify(users).countByRoleAndAccountStatus(Role.OPERATIONS_MANAGER, AccountStatus.ACTIVE);
        verify(users).countByRoleAndAccountStatus(Role.TEAM_MEMBER, AccountStatus.ACTIVE);
        verify(users).countByRoleAndAccountStatus(Role.COMPANY_MANAGER, AccountStatus.ACTIVE);
    }
}
