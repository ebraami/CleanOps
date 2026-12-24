package com.cleanops;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.cleanops.config.SecurityConfig;
import com.cleanops.dto.AdminDtos.CategoryPatchRequest;
import com.cleanops.dto.AdminDtos.CategoryRequest;
import com.cleanops.dto.AdminDtos.CategoryResponse;
import com.cleanops.dto.AdminDtos.CompanyResponse;
import com.cleanops.dto.AdminDtos.PlatformStats;
import com.cleanops.exception.ApiException;
import com.cleanops.exception.GlobalExceptionHandler;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.Role;
import com.cleanops.model.User;
import com.cleanops.repository.UserRepository;
import com.cleanops.security.JwtService;
import com.cleanops.service.AdminService;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(controllers = {
        com.cleanops.controller.AdminStatsController.class,
        com.cleanops.controller.AdminCompanyController.class,
        com.cleanops.controller.AdminCategoryController.class
})
@Import({SecurityConfig.class, JwtService.class, GlobalExceptionHandler.class})
@org.springframework.test.context.TestPropertySource(properties =
        "jwt.secret=AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=")
class AdminEndpointsControllerTest {
    @Autowired MockMvc mvc;
    @Autowired JwtService jwt;
    @MockBean AdminService service;
    @MockBean UserRepository users;

    @Test
    void platformStatsRequiresActivePlatformAdmin() throws Exception {
        UUID id = UUID.randomUUID(); activeUser(id, Role.PLATFORM_ADMIN);
        when(service.stats()).thenReturn(new PlatformStats(1, 1, 0, 2, 1, 3, 1,
                10, 2, 1, 4, 20.0, 5, 0, 0, 0));
        mvc.perform(get("/api/v1/admin/stats/platform").header("Authorization", bearer(id, Role.PLATFORM_ADMIN)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.totalReports").value(10));

        UUID citizenId = UUID.randomUUID(); activeUser(citizenId, Role.CITIZEN);
        mvc.perform(get("/api/v1/admin/stats/platform").header("Authorization", bearer(citizenId, Role.CITIZEN)))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
    }

    @Test
    void companyListPassesActiveAndSearchFilters() throws Exception {
        UUID adminId = UUID.randomUUID(); activeUser(adminId, Role.PLATFORM_ADMIN);
        when(service.companies(Boolean.TRUE, "Cairo")).thenReturn(List.of(
                new CompanyResponse(UUID.randomUUID(), UUID.randomUUID(), UUID.randomUUID(), "Cairo Clean", "INVITE123",
                        "Cairo", null, "ops@example.com", null, 2, 8, true, Instant.now(), 1, 2, 1)));

        mvc.perform(get("/api/v1/admin/companies?active=true&search=Cairo")
                        .header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN)))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].name").value("Cairo Clean"))
                .andExpect(jsonPath("$[0].inviteCode").value("INVITE123"));
        verify(service).companies(Boolean.TRUE, "Cairo");

        UUID citizenId = UUID.randomUUID(); activeUser(citizenId, Role.CITIZEN);
        mvc.perform(get("/api/v1/admin/companies")
                        .header("Authorization", bearer(citizenId, Role.CITIZEN)))
                .andExpect(status().isForbidden());
    }

    @Test
    void createCategoryReturns201AndDuplicateReturns409() throws Exception {
        UUID adminId = UUID.randomUUID(); activeUser(adminId, Role.PLATFORM_ADMIN);
        when(service.createCategory(any(CategoryRequest.class))).thenReturn(category("Plastic"));
        mvc.perform(post("/api/v1/admin/categories").header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"name\":\"Plastic\",\"description\":\"Plastic waste\",\"active\":true}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.name").value("Plastic"));

        when(service.createCategory(any(CategoryRequest.class))).thenThrow(
                new ApiException("CONFLICT", HttpStatus.CONFLICT, "Category name already exists"));
        mvc.perform(post("/api/v1/admin/categories").header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Plastic\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("CONFLICT"));
    }

    @Test
    void patchCategoryCoversSuccessNotFoundDuplicateAndEmptyBody() throws Exception {
        UUID adminId = UUID.randomUUID(); UUID categoryId = UUID.randomUUID();
        activeUser(adminId, Role.PLATFORM_ADMIN);
        when(service.updateCategory(eq(categoryId), any(CategoryPatchRequest.class))).thenReturn(category("Paper"));
        mvc.perform(patch("/api/v1/admin/categories/" + categoryId)
                        .header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Paper\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.name").value("Paper"));

        when(service.updateCategory(eq(categoryId), any(CategoryPatchRequest.class))).thenThrow(
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Category not found"));
        mvc.perform(patch("/api/v1/admin/categories/" + categoryId)
                        .header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"active\":false}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("NOT_FOUND"));

        when(service.updateCategory(eq(categoryId), any(CategoryPatchRequest.class))).thenThrow(
                new ApiException("CONFLICT", HttpStatus.CONFLICT, "Category name already exists"));
        mvc.perform(patch("/api/v1/admin/categories/" + categoryId)
                        .header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Plastic\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("CONFLICT"));

        mvc.perform(patch("/api/v1/admin/categories/" + categoryId)
                        .header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("VALIDATION_ERROR"));
    }

    @Test
    void categoryEndpointsRejectNonAdmin() throws Exception {
        for (Role role : List.of(Role.CITIZEN, Role.COMPANY_MANAGER,
                Role.OPERATIONS_MANAGER, Role.TEAM_MEMBER)) {
            UUID id = UUID.randomUUID(); activeUser(id, role);
            String auth = bearer(id, role);
            mvc.perform(get("/api/v1/admin/companies").header("Authorization", auth))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
            mvc.perform(get("/api/v1/admin/categories").header("Authorization", auth))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
            mvc.perform(post("/api/v1/admin/categories").header("Authorization", auth)
                            .contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Glass\"}"))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
            mvc.perform(patch("/api/v1/admin/categories/" + UUID.randomUUID()).header("Authorization", auth)
                            .contentType(MediaType.APPLICATION_JSON).content("{\"active\":false}"))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
            mvc.perform(get("/api/v1/admin/stats/platform").header("Authorization", auth))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("FORBIDDEN"));
        }
    }

    @Test
    void adminCategoryListIncludesActiveAndInactiveCategoriesInServiceOrder() throws Exception {
        UUID adminId = UUID.randomUUID(); activeUser(adminId, Role.PLATFORM_ADMIN);
        when(service.adminCategories()).thenReturn(List.of(
                new CategoryResponse(UUID.randomUUID(), "Glass", null, true),
                new CategoryResponse(UUID.randomUUID(), "Plastic", null, false)));

        mvc.perform(get("/api/v1/admin/categories")
                        .header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].name").value("Glass"))
                .andExpect(jsonPath("$[0].active").value(true))
                .andExpect(jsonPath("$[1].name").value("Plastic"))
                .andExpect(jsonPath("$[1].active").value(false));
        verify(service).adminCategories();
    }

    @Test
    void adminChangesCompanyStatus() throws Exception {
        UUID adminId = UUID.randomUUID();
        UUID companyId = UUID.randomUUID();
        activeUser(adminId, Role.PLATFORM_ADMIN);
        mvc.perform(patch("/api/v1/admin/companies/" + companyId)
                        .header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON).content("{\"active\":false}"))
                .andExpect(status().isOk());
        verify(service).setCompanyActive(companyId, false);
        mvc.perform(patch("/api/v1/admin/companies/" + companyId)
                        .header("Authorization", bearer(adminId, Role.PLATFORM_ADMIN))
                        .contentType(MediaType.APPLICATION_JSON).content("{}"))
                .andExpect(status().isBadRequest());
    }

    private void activeUser(UUID id, Role role) {
        User user = new User();
        ReflectionTestUtils.setField(user, "id", id);
        user.setFullName("Test user");
        user.setEmail("test@example.com");
        user.setRole(role);
        user.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(id)).thenReturn(Optional.of(user));
    }

    private String bearer(UUID id, Role role) {
        return "Bearer " + jwt.generateToken(id, role.name(), AccountStatus.ACTIVE.name(), null, null);
    }

    private CategoryResponse category(String name) {
        return new CategoryResponse(UUID.randomUUID(), name, null, true);
    }
}
