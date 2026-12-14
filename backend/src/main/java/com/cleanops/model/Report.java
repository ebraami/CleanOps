package com.cleanops.model;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "reports")
public class Report {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "citizen_id", nullable = false)
    private User citizen;
    @OneToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "location_id", nullable = false, unique = true)
    private Location location;
    @OneToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "image_id", nullable = false, unique = true)
    private Image image;
    @ManyToOne(fetch = FetchType.LAZY)
        @JoinColumn(name = "category_id")
    private Category category;
    @Column(name = "description", nullable = true, columnDefinition = "text")
    private String description;
    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 30)
    private ReportStatus status = ReportStatus.SUBMITTED;
    @Column(name = "severity_score", nullable = true)
    private BigDecimal severityScore;
    @Enumerated(EnumType.STRING)
    @Column(name = "severity_level", nullable = true, length = 20)
    private SeverityLevel severityLevel;
    @Enumerated(EnumType.STRING)
    @Column(name = "priority", nullable = true, length = 20)
    private Priority priority;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();
    @Column(name = "resolved_at", nullable = true)
    private Instant resolvedAt;

    public Report() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public User getCitizen() { return citizen; }
    public void setCitizen(User value) { this.citizen = value; }
    public Location getLocation() { return location; }
    public void setLocation(Location value) { this.location = value; }
    public Image getImage() { return image; }
    public void setImage(Image value) { this.image = value; }
    public Category getCategory() { return category; }
    public void setCategory(Category value) { this.category = value; }
    public String getDescription() { return description; }
    public void setDescription(String value) { this.description = value; }
    public ReportStatus getStatus() { return status; }
    public void setStatus(ReportStatus value) { this.status = value; }
    public BigDecimal getSeverityScore() { return severityScore; }
    public void setSeverityScore(BigDecimal value) { this.severityScore = value; }
    public SeverityLevel getSeverityLevel() { return severityLevel; }
    public void setSeverityLevel(SeverityLevel value) { this.severityLevel = value; }
    public Priority getPriority() { return priority; }
    public void setPriority(Priority value) { this.priority = value; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant value) { this.createdAt = value; }
    public Instant getResolvedAt() { return resolvedAt; }
    public void setResolvedAt(Instant value) { this.resolvedAt = value; }
}
