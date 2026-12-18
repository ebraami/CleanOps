package com.cleanops.controller;

import com.cleanops.dto.AdminDtos.PlatformStats;
import com.cleanops.exception.ApiException;
import com.cleanops.model.Role;
import com.cleanops.service.AdminService;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin/stats/platform")
public class AdminStatsController {
    private final AdminService service;
    public AdminStatsController(AdminService service) { this.service = service; }

    @GetMapping
    public PlatformStats stats(Authentication authentication) {
        requireAdmin(authentication);
        return service.stats();
    }

    static void requireAdmin(Authentication authentication) {
        if (authentication == null || !authentication.isAuthenticated()
                || authentication.getAuthorities().stream().noneMatch(a ->
                        a.getAuthority().equals("ROLE_" + Role.PLATFORM_ADMIN))
                || authentication.getAuthorities().stream().noneMatch(a ->
                        a.getAuthority().equals("STATUS_ACTIVE"))) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Platform administrator access required");
        }
    }
}
