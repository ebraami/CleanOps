package com.cleanops.controller;

import com.cleanops.dto.AdminDtos.CompanyResponse;
import com.cleanops.service.AdminService;
import java.util.List;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/admin/companies")
public class AdminCompanyController {
    private final AdminService service;
    public AdminCompanyController(AdminService service) { this.service = service; }
    @GetMapping
    public List<CompanyResponse> list(Authentication authentication,
            @RequestParam(required = false) Boolean active,
            @RequestParam(required = false) String search) {
        AdminStatsController.requireAdmin(authentication);
        return service.companies(active, search);
    }
}
