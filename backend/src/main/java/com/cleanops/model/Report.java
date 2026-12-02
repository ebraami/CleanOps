package com.cleanops.model;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.*;

@Entity
@Table(name = "reports")
public class Report {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "user_id", nullable = false)
    private User user;
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "category_id")
    private Category category;
    @Column(nullable = false)
    private double latitude;
    @Column(nullable = false)
    private double longitude;
    @Column(columnDefinition = "text")
    private String description;
    @Column(name = "severity_score", precision = 4, scale = 2)
    private BigDecimal severityScore;
    @Column(name = "severity_level", length = 20)
    private String severityLevel;
    @Column(name = "dominant_class", length = 100)
    private String dominantClass;
    @Column(name = "ai_status", nullable = false, length = 20)
    private String aiStatus = "PENDING";
    @Column(name = "report_flags", columnDefinition = "text")
    private String reportFlags = "[]";
    @Column(name = "current_status", nullable = false, length = 30)
    private String currentStatus = "SUBMITTED";
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;
    @Column(name = "updated_at", nullable = false)
    private Instant updatedAt;
    @OneToMany(mappedBy = "report", cascade = CascadeType.ALL, orphanRemoval = true)
    private List<Image> images = new ArrayList<>();

    @PrePersist
    void init() {
        Instant n = Instant.now();
        if (createdAt == null)
            createdAt = n;
        if (updatedAt == null)
            updatedAt = n;
    }

    @PreUpdate
    void touch() {
        updatedAt = Instant.now();
    }

    public Report() {
    }

    public Long getId() {
        return id;
    }

    public void setId(Long v) {
        id = v;
    }

    public User getUser() {
        return user;
    }

    public void setUser(User v) {
        user = v;
    }

    public Category getCategory() {
        return category;
    }

    public void setCategory(Category v) {
        category = v;
    }

    public double getLatitude() {
        return latitude;
    }

    public void setLatitude(double v) {
        latitude = v;
    }

    public double getLongitude() {
        return longitude;
    }

    public void setLongitude(double v) {
        longitude = v;
    }

    public String getDescription() {
        return description;
    }

    public void setDescription(String v) {
        description = v;
    }

    public BigDecimal getSeverityScore() {
        return severityScore;
    }

    public void setSeverityScore(BigDecimal v) {
        severityScore = v;
    }

    public String getSeverityLevel() {
        return severityLevel;
    }

    public void setSeverityLevel(String v) {
        severityLevel = v;
    }

    public String getDominantClass() {
        return dominantClass;
    }

    public void setDominantClass(String v) {
        dominantClass = v;
    }

    public String getAiStatus() {
        return aiStatus;
    }

    public void setAiStatus(String v) {
        aiStatus = v;
    }

    public String getReportFlags() {
        return reportFlags;
    }

    public void setReportFlags(String v) {
        reportFlags = v;
    }

    public String getCurrentStatus() {
        return currentStatus;
    }

    public void setCurrentStatus(String v) {
        currentStatus = v;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(Instant v) {
        createdAt = v;
    }

    public Instant getUpdatedAt() {
        return updatedAt;
    }

    public void setUpdatedAt(Instant v) {
        updatedAt = v;
    }

    public List<Image> getImages() {
        return images;
    }

    public void setImages(List<Image> v) {
        images = v;
    }
}
