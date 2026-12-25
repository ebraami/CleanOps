package com.cleanops;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.cleanops.model.Category;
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

@ExtendWith(MockitoExtension.class)
class AdminCategoryServiceTest {
    @Mock CompanyRepository companies;
    @Mock UserRepository users;
    @Mock ApplicationRepository applications;
    @Mock ReportRepository reports;
    @Mock CategoryRepository categories;
    @Mock TicketRepository tickets;
    @Mock CleaningTeamRepository teams;
    @InjectMocks AdminService service;

    @Test
    void adminCategoriesUsesNameSortedListAndIncludesInactiveRows() {
        Category inactive = category("Glass", false);
        Category active = category("Plastic", true);
        when(categories.findAllByOrderByNameAsc()).thenReturn(List.of(inactive, active));

        var result = service.adminCategories();

        assertThat(result).extracting(response -> response.name()).containsExactly("Glass", "Plastic");
        assertThat(result).extracting(response -> response.active()).containsExactly(false, true);
        verify(categories).findAllByOrderByNameAsc();
    }

    private Category category(String name, boolean active) {
        Category category = new Category();
        category.setName(name);
        category.setActive(active);
        return category;
    }
}
