package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "status_history")
public class StatusHistory {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "report_id", nullable = false)
    private Report report;
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "changed_by")
    private User changedBy;
    @Column(nullable = false, length = 30)
    private String status;
    @Column(columnDefinition = "text")
    private String note;
    @Column(name = "changed_at", nullable = false, updatable = false)
    private Instant changedAt;

    @PrePersist
    void init() {
        if (changedAt == null)
            changedAt = Instant.now();
    }

    public StatusHistory() {
    }

    public Long getId() {
        return id;
    }

    public void setId(Long v) {
        id = v;
    }

    public Report getReport() {
        return report;
    }

    public void setReport(Report v) {
        report = v;
    }

    public User getChangedBy() {
        return changedBy;
    }

    public void setChangedBy(User v) {
        changedBy = v;
    }

    public String getStatus() {
        return status;
    }

    public void setStatus(String v) {
        status = v;
    }

    public String getNote() {
        return note;
    }

    public void setNote(String v) {
        note = v;
    }

    public Instant getChangedAt() {
        return changedAt;
    }

    public void setChangedAt(Instant v) {
        changedAt = v;
    }
}
