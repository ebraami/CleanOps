package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "teams")
public class CleaningTeam {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "company_id", nullable = false)
    private Company company;
    @OneToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "ops_manager_id", nullable = false, unique = true)
    private User operationsManager;
    @Column(name = "name", nullable = false, length = 150)
    private String name;
    @Column(name = "max_members", nullable = true)
    private Integer maxMembers;
    @Column(name = "active", nullable = false)
    private Boolean active = false;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();

    public CleaningTeam() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public Company getCompany() { return company; }
    public void setCompany(Company value) { this.company = value; }
    public User getOperationsManager() { return operationsManager; }
    public void setOperationsManager(User value) { this.operationsManager = value; }
    public String getName() { return name; }
    public void setName(String value) { this.name = value; }
    public Integer getMaxMembers() { return maxMembers; }
    public void setMaxMembers(Integer value) { this.maxMembers = value; }
    public Boolean getActive() { return active; }
    public void setActive(Boolean value) { this.active = value; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant value) { this.createdAt = value; }
}
