package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "companies")
public class Company {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @Column(nullable = false, length = 180)
    private String name;
    @Column(name = "service_area", nullable = false, length = 150)
    private String serviceArea;
    @Column(name = "invite_code", nullable = false, unique = true, length = 32)
    private String inviteCode;
    @Column(nullable = false, length = 30)
    private String status = "PENDING";
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "reviewed_by")
    private User reviewedBy;
    @Column(name = "rejection_reason")
    private String rejectionReason;
    @Column(name = "created_at", nullable = false, updatable = false)
    private Instant createdAt;

    @PrePersist
    void init() {
        if (createdAt == null)
            createdAt = Instant.now();
    }

    public Company() {
    }

    public Long getId() {
        return id;
    }

    public void setId(Long v) {
        id = v;
    }

    public String getName() {
        return name;
    }

    public void setName(String v) {
        name = v;
    }

    public String getServiceArea() {
        return serviceArea;
    }

    public void setServiceArea(String v) {
        serviceArea = v;
    }

    public String getInviteCode() {
        return inviteCode;
    }

    public void setInviteCode(String v) {
        inviteCode = v;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String v) {
        status = v;
    }

    public User getReviewedBy() {
        return reviewedBy;
    }

    public void setReviewedBy(User v) {
        reviewedBy = v;
    }

    public String getRejectionReason() {
        return rejectionReason;
    }

    public void setRejectionReason(String v) {
        rejectionReason = v;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public void setCreatedAt(Instant v) {
        createdAt = v;
    }
}
