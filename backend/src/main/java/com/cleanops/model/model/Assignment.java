package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "assignments")
public class Assignment {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @OneToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "report_id", nullable = false, unique = true)
    private Report report;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "team_id", nullable = false)
    private CleaningTeam team;
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "assigned_by")
    private User assignedBy;
    @Column(columnDefinition = "text")
    private String note;
    @Column(name = "assigned_at", nullable = false, updatable = false)
    private Instant assignedAt;
    @Column(name = "completed_at")
    private Instant completedAt;

    @PrePersist
    void init() {
        if (assignedAt == null)
            assignedAt = Instant.now();
    }

    public Assignment() {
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

    public CleaningTeam getTeam() {
        return team;
    }

    public void setTeam(CleaningTeam v) {
        team = v;
    }

    public User getAssignedBy() {
        return assignedBy;
    }

    public void setAssignedBy(User v) {
        assignedBy = v;
    }

    public String getNote() {
        return note;
    }

    public void setNote(String v) {
        note = v;
    }

    public Instant getAssignedAt() {
        return assignedAt;
    }

    public void setAssignedAt(Instant v) {
        assignedAt = v;
    }

    public Instant getCompletedAt() {
        return completedAt;
    }

    public void setCompletedAt(Instant v) {
        completedAt = v;
    }
}
