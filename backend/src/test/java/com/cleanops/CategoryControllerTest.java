package com.cleanops;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.cleanops.controller.CategoryController;
import com.cleanops.model.Category;
import com.cleanops.repository.CategoryRepository;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class CategoryControllerTest {
    @Mock CategoryRepository categories;

    @Test
    void publicCategoryListUsesActiveOnlyRepositoryQuery() {
        Category active = category("Glass", true);
        when(categories.findByActiveTrueOrderByNameAsc()).thenReturn(List.of(active));

        var response = new CategoryController(categories).list();

        assertThat(response).hasSize(1);
        assertThat(response.get(0).name()).isEqualTo("Glass");
        assertThat(response.get(0).active()).isTrue();
        verify(categories).findByActiveTrueOrderByNameAsc();
    }

    private Category category(String name, boolean active) {
        Category category = new Category();
        category.setName(name);
        category.setActive(active);
        return category;
    }
}
