package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.ApplicationRepository;
import com.cleanops.repository.CompanyRepository;
import com.cleanops.repository.UserRepository;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import org.springframework.data.domain.Sort;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/admin/applications")
public class AdminApplicationController {
    private final ApplicationRepository applications;
    private final CompanyRepository companies;
    private final UserRepository users;

    public AdminApplicationController(ApplicationRepository applications,
            CompanyRepository companies, UserRepository users) {
        this.applications = applications;
        this.companies = companies;
        this.users = users;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public List<ApplicationView> list(Authentication auth,
            @RequestParam(required = false) ApplicationStatus status) {
        requireAdmin(auth);
        return applications.findAll(Sort.by(Sort.Direction.DESC, "submittedAt")).stream()
                .filter(a -> status == null || a.getStatus() == status)
                .map(AdminApplicationController::view).toList();
    }

    @PostMapping("/{applicationId}/approve")
    @Transactional
    public ApprovalResult approve(Authentication auth, @PathVariable UUID applicationId) {
        User admin = requireAdmin(auth);
        CompanyApplication application = applications.findByIdForUpdate(applicationId).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Company application not found"));
        if (application.getStatus() != ApplicationStatus.PENDING) {
            throw conflict("Only pending applications can be approved");
        }
        User manager = application.getApplicantUser();
        manager = users.findByIdForUpdate(manager.getId()).orElse(manager);
        if (manager.getAccountStatus() != AccountStatus.PENDING_APPROVAL) {
            throw conflict("Applicant account is not pending approval");
        }
        Instant now = Instant.now();
        application.setStatus(ApplicationStatus.APPROVED);
        application.setReviewedBy(admin);
        application.setReviewedAt(now);
        Company company = companies.findByApplication_Id(application.getId()).orElseGet(Company::new);
        company.setApplication(application);
        company.setManager(manager);
        company.setName(application.getCompanyName());
        company.setRegionName(application.getRegionName());
        company.setHeadquartersAddress(application.getHeadquartersAddress());
        company.setDescription(application.getDescription());
        company.setRegistrationNo(application.getRegistrationNo());
        company.setContactEmail(application.getContactEmail());
        company.setContactPhone(application.getContactPhone());
        company.setMaxOpsManagers(application.getMaxOpsManagers());
        company.setMaxTeamMembers(application.getMaxTeamMembers());
        company.setInviteCode(newInviteCode());
        company.setActive(true);
        company = companies.save(company);

        manager.setCompany(company);
        manager.setAccountStatus(AccountStatus.ACTIVE);
        manager.setApprovedAt(now);
        users.save(manager);
        applications.save(application);
        return new ApprovalResult(view(application), companyView(company));
    }

    @PostMapping("/{applicationId}/reject")
    @Transactional
    public ApplicationView reject(Authentication auth, @PathVariable UUID applicationId,
            @Valid @RequestBody RejectRequest request) {
        User admin = requireAdmin(auth);
        CompanyApplication application = applications.findByIdForUpdate(applicationId).orElseThrow(() ->
                new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Company application not found"));
        if (application.getStatus() != ApplicationStatus.PENDING) {
            throw conflict("Only pending applications can be rejected");
        }
        Instant now = Instant.now();
        application.setStatus(ApplicationStatus.REJECTED);
        application.setRejectionReason(request.rejectionReason().trim());
        application.setReviewedBy(admin);
        application.setReviewedAt(now);
        User applicant = application.getApplicantUser();
        applicant.setAccountStatus(AccountStatus.REJECTED);
        companies.findByApplication_Id(application.getId()).ifPresent(company -> {
            company.setActive(false);
            if (company.getId() != null && company.getName() != null && !company.getName().contains(" [rejected-")) {
                String tag = " [rejected-" + company.getId().toString().substring(0, 8) + "]";
                int maxBase = Math.max(1, 180 - tag.length());
                String base = company.getName().length() > maxBase ? company.getName().substring(0, maxBase) : company.getName();
                company.setName(base + tag);
            }
            companies.save(company);
        });
        users.save(applicant);
        return view(applications.save(application));
    }

    private User requireAdmin(Authentication auth) {
        UUID id;
        try { id = UUID.fromString(auth.getName()); }
        catch (RuntimeException ex) { throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Invalid user identity"); }
        User user = users.findById(id).orElseThrow(() ->
                new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Admin account not found"));
        if (user.getRole() != Role.PLATFORM_ADMIN || user.getAccountStatus() != AccountStatus.ACTIVE) {
            throw new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Platform administrator access required");
        }
        return user;
    }

    private String newInviteCode() {
        String value;
        do { value = UUID.randomUUID().toString().replace("-", "").substring(0, 10).toUpperCase(Locale.ROOT); }
        while (companies.existsByInviteCode(value));
        return value;
    }
    private static ApiException conflict(String message) {
        return new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, message);
    }
    private static ApplicationView view(CompanyApplication a) {
        User applicant = a.getApplicantUser();
        return new ApplicationView(a.getId(), new ApplicantView(applicant.getId(), applicant.getFullName(), applicant.getEmail()),
                a.getCompanyName(), a.getRegionName(), a.getHeadquartersAddress(), a.getDescription(),
                a.getRegistrationNo(), a.getContactEmail(), a.getContactPhone(), a.getMaxOpsManagers(),
                a.getMaxTeamMembers(), a.getStatus(), a.getRejectionReason(), a.getSubmittedAt(), a.getReviewedAt());
    }
    private static CompanyView companyView(Company c) {
        return new CompanyView(c.getId(), c.getName(), c.getInviteCode(), c.getActive(),
                c.getMaxOpsManagers(), c.getMaxTeamMembers());
    }

    public record ApplicantView(UUID id, String fullName, String email) {}
    public record ApplicationView(UUID id, ApplicantView applicant, String companyName, String regionName,
            String headquartersAddress, String description, String registrationNo, String contactEmail,
            String contactPhone, Integer maxOpsManagers, Integer maxTeamMembers, ApplicationStatus status,
            String rejectionReason, Instant submittedAt, Instant reviewedAt) {}
    public record CompanyView(UUID id, String name, String inviteCode, Boolean active,
            Integer maxOpsManagers, Integer maxTeamMembers) {}
    public record ApprovalResult(ApplicationView application, CompanyView company) {}
    public record RejectRequest(@NotBlank @Size(max = 2000) String rejectionReason) {
        public RejectRequest {
            rejectionReason = rejectionReason == null ? null : rejectionReason.trim();
        }
    }
}
