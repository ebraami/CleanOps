package com.cleanops;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.when;

import com.cleanops.exception.ApiException;
import com.cleanops.model.ApplicationStatus;
import com.cleanops.model.Company;
import com.cleanops.model.CompanyApplication;
import com.cleanops.model.User;
import java.util.Optional;
import java.util.UUID;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CategoryRepository;
import com.cleanops.repository.CleaningTeamRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.ReportRepository;
import com.cleanops.repository.TicketRepository;
import com.cleanops.repository.UserRepository;
import com.cleanops.service.AdminService;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

@ExtendWith(MockitoExtension.class)
class AdminServiceCompaniesTest {
    @Mock CompanyRepository companies;
    @Mock UserRepository users;
    @Mock ApplicationRepository applications;
    @Mock ReportRepository reports;
    @Mock CategoryRepository categories;
    @Mock TicketRepository tickets;
    @Mock CleaningTeamRepository teams;
    @InjectMocks AdminService service;

    @Test
    void adminCompanyResponseIncludesInviteCode() {
        Company company = new Company();
        ReflectionTestUtils.setField(company, "id", java.util.UUID.randomUUID());
        company.setName("Clean Co");
        company.setRegionName("Cairo");
        company.setContactEmail("contact@example.com");
        company.setInviteCode("CLEAN123");
        CompanyApplication application = new CompanyApplication();
        ReflectionTestUtils.setField(application, "id", java.util.UUID.randomUUID());
        application.setStatus(com.cleanops.model.ApplicationStatus.APPROVED);
        company.setApplication(application);
        User manager = new User();
        ReflectionTestUtils.setField(manager, "id", java.util.UUID.randomUUID());
        company.setManager(manager);
        when(companies.findAll()).thenReturn(List.of(company));

        var result = service.companies(null, null);

        assertThat(result).hasSize(1);
        assertThat(result.get(0).inviteCode()).isEqualTo("CLEAN123");
    }

    @Test
    void setCompanyActiveRejectsUnapprovedCompany() {
        UUID companyId = UUID.randomUUID();
        Company company = new Company();
        ReflectionTestUtils.setField(company, "id", companyId);
        company.setActive(false);
        CompanyApplication pending = new CompanyApplication();
        pending.setStatus(ApplicationStatus.PENDING);
        company.setApplication(pending);
        when(companies.findByIdForUpdate(companyId)).thenReturn(Optional.of(company));

        assertThatThrownBy(() -> service.setCompanyActive(companyId, true))
                .isInstanceOf(ApiException.class)
                .extracting("code")
                .isEqualTo("STATE_CONFLICT");
        assertThat(company.getActive()).isFalse();
    }
}
