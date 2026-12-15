package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "companies")
public class Company {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @OneToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "application_id", nullable = false, unique = true)
    private CompanyApplication application;
    @OneToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "manager_user_id", nullable = false, unique = true)
    private User manager;
    @Column(name = "name", nullable = false, length = 180, unique = true)
    private String name;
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
    @Column(name = "invite_code", nullable = false, length = 32, unique = true)
    private String inviteCode;
    @Column(name = "max_ops_managers", nullable = false)
    private Integer maxOpsManagers;
    @Column(name = "max_team_members", nullable = false)
    private Integer maxTeamMembers;
    @Column(name = "active", nullable = false)
    private Boolean active = true;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public Company() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public CompanyApplication getApplication() { return application; }
    public void setApplication(CompanyApplication value) { this.application = value; }
    public User getManager() { return manager; }
    public void setManager(User value) { this.manager = value; }
    public String getName() { return name; }
    public void setName(String value) { this.name = value; }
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
    public String getInviteCode() { return inviteCode; }
    public void setInviteCode(String value) { this.inviteCode = value; }
    public Integer getMaxOpsManagers() { return maxOpsManagers; }
    public void setMaxOpsManagers(Integer value) { this.maxOpsManagers = value; }
    public Integer getMaxTeamMembers() { return maxTeamMembers; }
    public void setMaxTeamMembers(Integer value) { this.maxTeamMembers = value; }
    public Boolean getActive() { return active; }
    public void setActive(Boolean value) { this.active = value; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant value) { this.createdAt = value; }
}
