package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "applications")
public class CompanyApplication {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "applicant_user_id", nullable = false)
    private User applicantUser;
    @ManyToOne(fetch = FetchType.LAZY)
        @JoinColumn(name = "reviewed_by")
    private User reviewedBy;
    @Column(name = "company_name", nullable = false, length = 180)
    private String companyName;
    @Column(name = "region_name", nullable = false, length = 120)
    private String regionName;
    @Column(name = "headquarters_address", nullable = true, length = 255)
    private String headquartersAddress;
    @Column(name = "description", nullable = true, columnDefinition = "text")
    private String description;
    @Column(name = "registration_no", nullable = true, length = 100)
    private String registrationNo;
    @Column(name = "contact_email", nullable = false, length = 255)
    private String contactEmail;
    @Column(name = "contact_phone", nullable = true, length = 30)
    private String contactPhone;
    @Column(name = "max_ops_managers", nullable = false)
    private Integer maxOpsManagers;
    @Column(name = "max_team_members", nullable = false)
    private Integer maxTeamMembers;
    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    private ApplicationStatus status = ApplicationStatus.PENDING;
    @Column(name = "rejection_reason", nullable = true, columnDefinition = "text")
    private String rejectionReason;
    @Column(name = "submitted_at", nullable = false)
    private Instant submittedAt = Instant.now();
    @Column(name = "reviewed_at", nullable = true)
    private Instant reviewedAt;

    public CompanyApplication() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public User getApplicantUser() { return applicantUser; }
    public void setApplicantUser(User value) { this.applicantUser = value; }
    public User getReviewedBy() { return reviewedBy; }
    public void setReviewedBy(User value) { this.reviewedBy = value; }
    public String getCompanyName() { return companyName; }
    public void setCompanyName(String value) { this.companyName = value; }
    public String getRegionName() { return regionName; }
    public void setRegionName(String value) { this.regionName = value; }
    public String getHeadquartersAddress() { return headquartersAddress; }
    public void setHeadquartersAddress(String value) { this.headquartersAddress = value; }
    public String getDescription() { return description; }
    public void setDescription(String value) { this.description = value; }
    public String getRegistrationNo() { return registrationNo; }
    public void setRegistrationNo(String value) { this.registrationNo = value; }
    public String getContactEmail() { return contactEmail; }
    public void setContactEmail(String value) { this.contactEmail = value; }
    public String getContactPhone() { return contactPhone; }
    public void setContactPhone(String value) { this.contactPhone = value; }
    public Integer getMaxOpsManagers() { return maxOpsManagers; }
    public void setMaxOpsManagers(Integer value) { this.maxOpsManagers = value; }
    public Integer getMaxTeamMembers() { return maxTeamMembers; }
    public void setMaxTeamMembers(Integer value) { this.maxTeamMembers = value; }
    public ApplicationStatus getStatus() { return status; }
    public void setStatus(ApplicationStatus value) { this.status = value; }
    public String getRejectionReason() { return rejectionReason; }
    public void setRejectionReason(String value) { this.rejectionReason = value; }
    public Instant getSubmittedAt() { return submittedAt; }
    public void setSubmittedAt(Instant value) { this.submittedAt = value; }
    public Instant getReviewedAt() { return reviewedAt; }
    public void setReviewedAt(Instant value) { this.reviewedAt = value; }
}
