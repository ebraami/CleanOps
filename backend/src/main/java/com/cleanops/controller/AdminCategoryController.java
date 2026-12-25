package com.cleanops.controller;

import com.cleanops.dto.AdminDtos.CategoryPatchRequest;
import com.cleanops.dto.AdminDtos.CategoryRequest;
import com.cleanops.dto.AdminDtos.CategoryResponse;
import com.cleanops.exception.ApiException;
import com.cleanops.service.AdminService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin/categories")
public class AdminCategoryController {
    private final AdminService service;
    public AdminCategoryController(AdminService service) { this.service = service; }

    @GetMapping
    public List<CategoryResponse> list(Authentication authentication) {
        AdminStatsController.requireAdmin(authentication);
        return service.adminCategories();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public CategoryResponse create(Authentication authentication, @Valid @RequestBody CategoryRequest body) {
        AdminStatsController.requireAdmin(authentication);
        return service.createCategory(body);
    }
    @PatchMapping("/{categoryId}")
    public CategoryResponse update(Authentication authentication, @PathVariable UUID categoryId,
            @Valid @RequestBody CategoryPatchRequest body) {
        AdminStatsController.requireAdmin(authentication);
        if (!body.hasAnyChange()) {
            throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST,
                    "At least one category field must be provided");
        }
        return service.updateCategory(categoryId, body);
    }
}
