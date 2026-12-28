package com.cleanops.service;

import com.cleanops.dto.AdminDtos.*;
import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.*;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import java.util.stream.Stream;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class AdminService {
    private final CompanyRepository companies;
    private final UserRepository users;
    private final ApplicationRepository applications;
    private final ReportRepository reports;
    private final CategoryRepository categories;
    private final TicketRepository tickets;
    private final CleaningTeamRepository teams;
    private final AreaRepository areas;

    public AdminService(CompanyRepository companies, UserRepository users,
            ApplicationRepository applications, ReportRepository reports,
            CategoryRepository categories, TicketRepository tickets, CleaningTeamRepository teams) {
        this(companies, users, applications, reports, categories, tickets, teams, null);
    }

    @org.springframework.beans.factory.annotation.Autowired
    public AdminService(CompanyRepository companies, UserRepository users,
            ApplicationRepository applications, ReportRepository reports,
            CategoryRepository categories, TicketRepository tickets, CleaningTeamRepository teams,
            AreaRepository areas) {
        this.companies = companies; this.users = users; this.applications = applications;
        this.reports = reports; this.categories = categories; this.tickets = tickets; this.teams = teams;
        this.areas = areas;
    }

    @Transactional(readOnly = true)
    public List<CompanyResponse> companies(Boolean active, String search) {
        String term = search == null ? null : search.trim().toLowerCase(Locale.ROOT);
        return companies.findAll().stream()
                .filter(AdminService::isApprovedCompany)
                .filter(c -> active == null || active.equals(c.getActive()))
                .filter(c -> term == null || term.isEmpty()
                        || c.getName().toLowerCase(Locale.ROOT).contains(term)
                        || c.getRegionName().toLowerCase(Locale.ROOT).contains(term)
                        || (c.getRegistrationNo() != null && c.getRegistrationNo().toLowerCase(Locale.ROOT).contains(term))
                        || (c.getInviteCode() != null && c.getInviteCode().toLowerCase(Locale.ROOT).contains(term))
                        || c.getContactEmail().toLowerCase(Locale.ROOT).contains(term))
                .map(this::companyView)
                .toList();
    }

    private static boolean isApprovedCompany(Company c) {
        return c.getApplication() != null && c.getApplication().getStatus() == ApplicationStatus.APPROVED;
    }

    @Transactional
    public CompanyResponse setCompanyActive(UUID companyId, boolean active) {
        var company = companies.findByIdForUpdate(companyId).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Company not found"));
        if (active && !isApprovedCompany(company)) {
            throw new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT,
                    "Only approved companies can be activated");
        }
        company.setActive(active);
        if (!active && areas != null) {
            for (CleaningTeam t : teams.findByCompany_Id(companyId)) {
                if (Boolean.TRUE.equals(t.getActive())) {
                    t.setActive(false);
                    teams.save(t);
                }
                areas.findByTeam_Id(t.getId()).ifPresent(a -> {
                    if (Boolean.TRUE.equals(a.getActive())) {
                        a.setActive(false);
                        areas.save(a);
                    }
                });
            }
        }
        companies.saveAndFlush(company);
        return companyView(company);
    }
    private CompanyResponse companyView(Company c) {
        return new CompanyResponse(c.getId(), c.getApplication().getId(), c.getManager().getId(),
                        c.getName(), c.getInviteCode(), c.getRegionName(), c.getRegistrationNo(), c.getContactEmail(),
                        c.getContactPhone(), c.getMaxOpsManagers(), c.getMaxTeamMembers(), c.getActive(),
                        c.getCreatedAt(), users.countByCompany_IdAndRoleAndAccountStatusIn(c.getId(),
                                Role.OPERATIONS_MANAGER, List.of(AccountStatus.ACTIVE, AccountStatus.PENDING_APPROVAL)),
                        users.countByCompany_IdAndRoleAndAccountStatusIn(c.getId(), Role.TEAM_MEMBER,
                                List.of(AccountStatus.ACTIVE, AccountStatus.PENDING_APPROVAL)),
                        teams.countByCompany_IdAndActiveTrue(c.getId()));
    }
    @Transactional(readOnly = true)
    public List<CategoryResponse> adminCategories() {
        return categories.findAllByOrderByNameAsc().stream()
                .map(AdminService::categoryView)
                .toList();
    }

    @Transactional
    public CategoryResponse createCategory(CategoryRequest request) {
        String name = requireName(request.name()); ensureUnique(name, null);
        Category category = new Category(); category.setName(name);
        category.setDescription(trimToNull(request.description()));
        category.setActive(request.active() == null || request.active());
        return categoryView(categories.save(category));
    }

    @Transactional
    public CategoryResponse updateCategory(UUID id, CategoryPatchRequest request) {
        Category category = categories.findById(id).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Category not found"));
        String name = request.name() == null ? category.getName() : requireName(request.name());
        ensureUnique(name, id); category.setName(name);
        if (request.description() != null) category.setDescription(trimToNull(request.description()));
        if (request.active() != null) category.setActive(request.active());
        return categoryView(categories.save(category));
    }

    @Transactional(readOnly = true)
    public PlatformStats stats() {
        List<ReportStatus> nonCancelledStatuses = Stream.of(ReportStatus.values())
                .filter(status -> status != ReportStatus.CANCELLED).toList();
        long totalReports = reports.countByStatusIn(nonCancelledStatuses);
        long resolved = reports.countByStatus(ReportStatus.RESOLVED);
        long pendingAi = reports.countByStatus(ReportStatus.PENDING_AI);
        long backlog = reports.countByStatusIn(List.of(ReportStatus.SUBMITTED, ReportStatus.ANALYZED,
                ReportStatus.PENDING_AI, ReportStatus.ASSIGNED, ReportStatus.IN_PROGRESS,
                ReportStatus.PENDING_REVIEW, ReportStatus.REOPENED));
        double resolutionRate = totalReports == 0 ? 0.0
                : Math.round(resolved * 10000.0 / totalReports) / 100.0;
        long approvedCompaniesCount = companies.findAll().stream().filter(AdminService::isApprovedCompany).count();
        long activeApprovedCompaniesCount = companies.findAll().stream()
                .filter(AdminService::isApprovedCompany)
                .filter(c -> Boolean.TRUE.equals(c.getActive()))
                .count();
        return new PlatformStats(approvedCompaniesCount, activeApprovedCompaniesCount,
                applications.countByStatus(ApplicationStatus.PENDING),
                users.countByRoleAndAccountStatus(Role.CITIZEN, AccountStatus.ACTIVE),
                users.countByRoleAndAccountStatus(Role.OPERATIONS_MANAGER, AccountStatus.ACTIVE),
                users.countByRoleAndAccountStatus(Role.TEAM_MEMBER, AccountStatus.ACTIVE),
                users.countByRoleAndAccountStatus(Role.COMPANY_MANAGER, AccountStatus.ACTIVE),
                totalReports, resolved, pendingAi, backlog,
                resolutionRate,
                categories.countByActiveTrue(), tickets.countByTicketTypeAndStatusIn(TicketType.GENERAL_APP_FEEDBACK,
                        List.of(TicketStatus.OPEN)),
                tickets.countByTicketTypeAndStatusIn(TicketType.GENERAL_APP_FEEDBACK,
                        List.of(TicketStatus.IN_REVIEW)),
                tickets.countByTicketTypeAndStatusIn(TicketType.GENERAL_APP_FEEDBACK,
                        List.of(TicketStatus.RESOLVED, TicketStatus.CLOSED)));
    }

    private void ensureUnique(String name, UUID exceptId) {
        boolean exists = exceptId == null ? categories.existsByNameIgnoreCase(name)
                : categories.existsByNameIgnoreCaseAndIdNot(name, exceptId);
        if (exists) throw new ApiException("CONFLICT", HttpStatus.CONFLICT, "Category name already exists");
    }
    private static String requireName(String raw) {
        if (raw == null || raw.isBlank() || raw.trim().length() > 100) {
            throw new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST, "Name is required and must be at most 100 characters");
        }
        return raw.trim();
    }
    private static String trimToNull(String value) { return value == null || value.isBlank() ? null : value.trim(); }
    private static CategoryResponse categoryView(Category c) {
        return new CategoryResponse(c.getId(), c.getName(), c.getDescription(), c.getActive());
    }
}
