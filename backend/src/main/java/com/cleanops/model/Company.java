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

    @OneToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "application_id", nullable = false, unique = true)
    private Application application;

    @OneToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "manager_user_id", nullable = false, unique = true)
    private User managerUser;

    @Column(nullable = false, unique = true, length = 180)
    private String name;

    @Column(name = "region_name", nullable = false, length = 120)
    private String regionName;

    @Column(name = "headquarters_address", length = 255)
    private String headquartersAddress;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Column(name = "registration_no", length = 100)
    private String registrationNo;

    @Column(name = "contact_email", nullable = false, length = 255)
    private String contactEmail;

    @Column(name = "contact_phone", length = 30)
    private String contactPhone;

    @Column(name = "invite_code", nullable = false, unique = true, length = 32)
    private String inviteCode;

    @Column(name = "max_ops_managers", nullable = false)
    private Integer maxOpsManagers;

    @Column(name = "max_team_members", nullable = false)
    private Integer maxTeamMembers;

    @Column(nullable = false)
    private Boolean active = true;

    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @PrePersist
    void init() {
        if (active == null) {
            active = true;
        }
        if (createdAt == null) {
            createdAt = Instant.now();
        }
    }

    public Company() {
    }

    public UUID getId() {
        return id;
    }

    public void setId(UUID id) {
        this.id = id;
    }

    public Application getApplication() {
        return application;
    }

    public void setApplication(Application application) {
        this.application = application;
    }

    public User getManagerUser() {
        return managerUser;
    }

    public void setManagerUser(User managerUser) {
        this.managerUser = managerUser;
    }

    public String getName() {
        return name;
    }

    public void setName(String name) {
        this.name = name;
    }

    public String getRegionName() {
        return regionName;
    }

    public void setRegionName(String regionName) {
        this.regionName = regionName;
    }

    public String getHeadquartersAddress() {
        return headquartersAddress;
    }

    public void setHeadquartersAddress(String headquartersAddress) {
        this.headquartersAddress = headquartersAddress;
    }

    public String getDescription() {
        return description;
    }

    public void setDescription(String description) {
        this.description = description;
    }

    public String getRegistrationNo() {
        return registrationNo;
    }

    public void setRegistrationNo(String registrationNo) {
        this.registrationNo = registrationNo;
    }

    public String getContactEmail() {
        return contactEmail;
    }

    public void setContactEmail(String contactEmail) {
        this.contactEmail = contactEmail;
    }

    public String getContactPhone() {
        return contactPhone;
    }

    public void setContactPhone(String contactPhone) {
        this.contactPhone = contactPhone;
    }

    public String getInviteCode() {
        return inviteCode;
    }

    public void setInviteCode(String inviteCode) {
        this.inviteCode = inviteCode;
    }

    public Integer getMaxOpsManagers() {
        return maxOpsManagers;
    }

    public void setMaxOpsManagers(Integer maxOpsManagers) {
        this.maxOpsManagers = maxOpsManagers;
    }

    public Integer getMaxTeamMembers() {
        return maxTeamMembers;
    }

    public void setMaxTeamMembers(Integer maxTeamMembers) {
        this.maxTeamMembers = maxTeamMembers;
    }

    public Boolean getActive() {
        return active;
    }

    public void setActive(Boolean active) {
        this.active = active;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(Instant createdAt) {
        this.createdAt = createdAt;
    }
}
