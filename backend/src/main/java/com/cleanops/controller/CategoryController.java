package com.cleanops.controller;

import com.cleanops.dto.CategoryResponse;
import com.cleanops.repository.CategoryRepository;
import java.util.List;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** AC-09 active waste category listing. */
@RestController
@RequestMapping("/api/v1/categories")
public class CategoryController {
    private final CategoryRepository repo;

    public CategoryController(CategoryRepository repo) {
        this.repo = repo;
    }

    @GetMapping
    public List<CategoryResponse> list() {
        return repo.findByActiveTrueOrderByNameAsc().stream()
                .map(c -> new CategoryResponse(
                        c.getId(),
                        c.getName(),
                        c.getDescription(),
                        Boolean.TRUE.equals(c.getActive())))
                .toList();
    }
}
