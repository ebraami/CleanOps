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
    @Column(name = "email", nullable = false, length = 255, unique = true)
    private String email;
    @Column(name = "password_hash", nullable = true, length = 255)
    private String passwordHash;
    @Enumerated(EnumType.STRING)
    @Column(name = "auth_provider", nullable = false, length = 20)
    private AuthProvider authProvider = AuthProvider.LOCAL;
    @Column(name = "google_id", nullable = true, length = 255, unique = true)
    private String googleId;
    @Column(name = "phone", nullable = true, length = 30)
    private String phone;
    @Enumerated(EnumType.STRING)
    @Column(name = "role", nullable = false, length = 30)
    private Role role;
    @Enumerated(EnumType.STRING)
    @Column(name = "account_status", nullable = false, length = 30)
    private AccountStatus accountStatus = AccountStatus.ACTIVE;
    @Column(name = "approved_at", nullable = true)
    private Instant approvedAt;
    @ManyToOne(fetch = FetchType.LAZY)
        @JoinColumn(name = "company_id")
    private Company company;
    @ManyToOne(fetch = FetchType.LAZY)
        @JoinColumn(name = "team_id")
    private CleaningTeam team;

    public User() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public String getFullName() { return fullName; }
    public void setFullName(String value) { this.fullName = value; }
    public String getEmail() { return email; }
    public void setEmail(String value) { this.email = value; }
    public String getPasswordHash() { return passwordHash; }
    public void setPasswordHash(String value) { this.passwordHash = value; }
    public AuthProvider getAuthProvider() { return authProvider; }
    public void setAuthProvider(AuthProvider value) { this.authProvider = value; }
    public String getGoogleId() { return googleId; }
    public void setGoogleId(String value) { this.googleId = value; }
    public String getPhone() { return phone; }
    public void setPhone(String value) { this.phone = value; }
    public Role getRole() { return role; }
    public void setRole(Role value) { this.role = value; }
    public AccountStatus getAccountStatus() { return accountStatus; }
    public void setAccountStatus(AccountStatus value) { this.accountStatus = value; }
    public Instant getApprovedAt() { return approvedAt; }
    public void setApprovedAt(Instant value) { this.approvedAt = value; }
    public Company getCompany() { return company; }
    public void setCompany(Company value) { this.company = value; }
    public CleaningTeam getTeam() { return team; }
    public void setTeam(CleaningTeam value) { this.team = value; }
}
