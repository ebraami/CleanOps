package com.cleanops.dto;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.UUID;

public final class AdminDtos {
    private AdminDtos() {}

    public record CategoryRequest(@NotBlank @Size(max = 100) String name,
            @Size(max = 2000) String description, Boolean active) {}
    public record CategoryPatchRequest(@Size(max = 100) String name,
            @Size(max = 2000) String description, Boolean active) {
        public boolean hasAnyChange() {
            return name != null || description != null || active != null;
        }
    }
    public record CategoryResponse(UUID id, String name, String description, Boolean active) {}
    public record CompanyResponse(UUID id, UUID applicationId, UUID managerUserId,
            String name, String inviteCode, String regionName, String registrationNo, String contactEmail,
            String contactPhone, Integer maxOpsManagers, Integer maxTeamMembers,
            Boolean active, Instant createdAt, long occupiedOpsManagers,
            long occupiedTeamMembers, long activeTeamsCount) {}
    public record PlatformStats(long totalCompanies, long activeCompanies,
            long pendingApplicationsCount, long citizens, long opsManagers,
            long teamMembers, long companyManagers, long totalReports, long resolvedReports,
            long pendingAiReports, long openBacklogCount, double resolutionRatePct,
            long activeCategoriesCount, long openFeedbackCount,
            long inReviewFeedbackCount, long resolvedFeedbackCount) {}
}
