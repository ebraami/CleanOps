package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "assignments", uniqueConstraints =
        @UniqueConstraint(name = "uq_assignments_id_report", columnNames = {"id", "report_id"}))
public class Assignment {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "report_id", nullable = false)
    private Report report;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "team_id", nullable = false)
    private CleaningTeam team;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "ops_manager_id", nullable = false)
    private User operationsManager;
    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 30)
    private AssignmentStatus status = AssignmentStatus.ASSIGNED;
    @Column(name = "instructions", nullable = true, columnDefinition = "text")
    private String instructions;
    @Column(name = "assigned_at", nullable = false)
    private Instant assignedAt = Instant.now();
    @Column(name = "started_at", nullable = true)
    private Instant startedAt;
    @Column(name = "completed_at", nullable = true)
    private Instant completedAt;

    public Assignment() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public Report getReport() { return report; }
    public void setReport(Report value) { this.report = value; }
    public CleaningTeam getTeam() { return team; }
    public void setTeam(CleaningTeam value) { this.team = value; }
    public User getOperationsManager() { return operationsManager; }
    public void setOperationsManager(User value) { this.operationsManager = value; }
    public AssignmentStatus getStatus() { return status; }
    public void setStatus(AssignmentStatus value) { this.status = value; }
    public String getInstructions() { return instructions; }
    public void setInstructions(String value) { this.instructions = value; }
    public Instant getAssignedAt() { return assignedAt; }
    public void setAssignedAt(Instant value) { this.assignedAt = value; }
    public Instant getStartedAt() { return startedAt; }
    public void setStartedAt(Instant value) { this.startedAt = value; }
    public Instant getCompletedAt() { return completedAt; }
    public void setCompletedAt(Instant value) { this.completedAt = value; }
}
