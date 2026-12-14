package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "users")
public class User {
    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @Column(name = "full_name", nullable = false, length = 150)
    private String fullName;
    @Column(nullable = false, unique = true, length = 255)
    private String email;
    @Column(name = "password_hash", length = 255)
    private String passwordHash;
    @Column(name = "auth_provider", nullable = false, length = 20)
    private String authProvider = "LOCAL";
    @Column(name = "google_id", unique = true, length = 255)
    private String googleId;
    @Column(length = 30)
    private String phone;
    @Column(nullable = false, length = 30)
    private String role = "CITIZEN";
    @Column(name = "account_status", nullable = false, length = 30)
    private String accountStatus = "ACTIVE";
    @Column(name = "approved_at")
    private Instant approvedAt;
    @Column(name = "company_id")
    private UUID companyId;
    @Column(name = "team_id")
    private UUID teamId;

    public UUID getId() { return id; }
    public void setId(UUID v) { id = v; }
    public String getFullName() { return fullName; }
    public void setFullName(String v) { fullName = v; }
    public String getEmail() { return email; }
    public void setEmail(String v) { email = v; }
    public String getPasswordHash() { return passwordHash; }
    public void setPasswordHash(String v) { passwordHash = v; }
    public String getAuthProvider() { return authProvider; }
    public void setAuthProvider(String v) { authProvider = v; }
    public String getGoogleId() { return googleId; }
    public void setGoogleId(String v) { googleId = v; }
    public String getPhone() { return phone; }
    public void setPhone(String v) { phone = v; }
    public String getRole() { return role; }
    public void setRole(String v) { role = v; }
    public String getAccountStatus() { return accountStatus; }
    public void setAccountStatus(String v) { accountStatus = v; }
    public Instant getApprovedAt() { return approvedAt; }
    public void setApprovedAt(Instant v) { approvedAt = v; }
    public UUID getCompanyId() { return companyId; }
    public void setCompanyId(UUID v) { companyId = v; }
    public UUID getTeamId() { return teamId; }
    public void setTeamId(UUID v) { teamId = v; }
}