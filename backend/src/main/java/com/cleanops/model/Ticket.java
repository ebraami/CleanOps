package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "tickets")
public class Ticket {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "created_by", nullable = false)
    private User createdBy;
    @ManyToOne(fetch = FetchType.LAZY)
        @JoinColumn(name = "report_id")
    private Report report;
    @ManyToOne(fetch = FetchType.LAZY)
        @JoinColumn(name = "reviewed_by")
    private User reviewedBy;
    @Enumerated(EnumType.STRING)
    @Column(name = "ticket_type", nullable = false, length = 30)
    private TicketType ticketType;
    @Column(name = "subject", nullable = false, length = 200)
    private String subject;
    @Column(name = "description", nullable = false, columnDefinition = "text")
    private String description;
    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 20)
    private TicketStatus status = TicketStatus.OPEN;
    @Column(name = "resolution_note", nullable = true, columnDefinition = "text")
    private String resolutionNote;
    @Column(name = "created_at", nullable = false)
    private Instant createdAt = Instant.now();
    @Column(name = "resolved_at", nullable = true)
    private Instant resolvedAt;

    public Ticket() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public User getCreatedBy() { return createdBy; }
    public void setCreatedBy(User value) { this.createdBy = value; }
    public Report getReport() { return report; }
    public void setReport(Report value) { this.report = value; }
    public User getReviewedBy() { return reviewedBy; }
    public void setReviewedBy(User value) { this.reviewedBy = value; }
    public TicketType getTicketType() { return ticketType; }
    public void setTicketType(TicketType value) { this.ticketType = value; }
    public String getSubject() { return subject; }
    public void setSubject(String value) { this.subject = value; }
    public String getDescription() { return description; }
    public void setDescription(String value) { this.description = value; }
    public TicketStatus getStatus() { return status; }
    public void setStatus(TicketStatus value) { this.status = value; }
    public String getResolutionNote() { return resolutionNote; }
    public void setResolutionNote(String value) { this.resolutionNote = value; }
    public Instant getCreatedAt() { return createdAt; }
    public void setCreatedAt(Instant value) { this.createdAt = value; }
    public Instant getResolvedAt() { return resolvedAt; }
    public void setResolvedAt(Instant value) { this.resolvedAt = value; }
}
