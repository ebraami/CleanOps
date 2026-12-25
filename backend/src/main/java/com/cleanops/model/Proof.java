package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;
import java.math.BigDecimal;

@Entity
@Table(name = "proofs")
public class Proof {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "assignment_id", nullable = false)
    private Assignment assignment;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "report_id", nullable = false)
    private Report report;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "submitted_by", nullable = false)
    private User submittedBy;
    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "reviewed_by")
    private User reviewedBy;
    @Column(name = "photo_url", nullable = false, columnDefinition = "text")
    private String photoUrl;
    @Column(name = "completion_notes", columnDefinition = "text")
    private String completionNotes;
    @Enumerated(EnumType.STRING)
    @Column(name = "review_status", nullable = false, length = 20)
    private ReviewStatus reviewStatus = ReviewStatus.PENDING;
    @Column(name = "review_notes", columnDefinition = "text")
    private String reviewNotes;
    @Column(name = "submitted_at", nullable = false)
    private Instant submittedAt = Instant.now();
    @Column(name = "reviewed_at")
    private Instant reviewedAt;
    @Column(name = "ai_cleared")
    private Boolean aiCleared;
    @Column(name = "ai_duplicate_suspect")
    private Boolean aiDuplicateSuspect;
    @Column(name = "ai_after_score")
    private BigDecimal aiAfterScore;
    @Column(name = "ai_audit_summary", columnDefinition = "text")
    private String aiAuditSummary;
    @Column(name = "ai_blur_warning")
    private Boolean aiBlurWarning;

    public Boolean getAiCleared(){return aiCleared;} public void setAiCleared(Boolean v){aiCleared=v;}
    public Boolean getAiDuplicateSuspect(){return aiDuplicateSuspect;} public void setAiDuplicateSuspect(Boolean v){aiDuplicateSuspect=v;}
    public BigDecimal getAiAfterScore(){return aiAfterScore;} public void setAiAfterScore(BigDecimal v){aiAfterScore=v;}
    public String getAiAuditSummary(){return aiAuditSummary;} public void setAiAuditSummary(String v){aiAuditSummary=v;}
    public Boolean getAiBlurWarning(){return aiBlurWarning;} public void setAiBlurWarning(Boolean v){aiBlurWarning=v;}

    public Proof() {}
    public UUID getId(){return id;} public void setId(UUID v){id=v;}
    public Assignment getAssignment(){return assignment;} public void setAssignment(Assignment v){assignment=v;}
    public Report getReport(){return report;} public void setReport(Report v){report=v;}
    public User getSubmittedBy(){return submittedBy;} public void setSubmittedBy(User v){submittedBy=v;}
    public User getReviewedBy(){return reviewedBy;} public void setReviewedBy(User v){reviewedBy=v;}
    public String getPhotoUrl(){return photoUrl;} public void setPhotoUrl(String v){photoUrl=v;}
    public String getCompletionNotes(){return completionNotes;} public void setCompletionNotes(String v){completionNotes=v;}
    public ReviewStatus getReviewStatus(){return reviewStatus;} public void setReviewStatus(ReviewStatus v){reviewStatus=v;}
    public String getReviewNotes(){return reviewNotes;} public void setReviewNotes(String v){reviewNotes=v;}
    public Instant getSubmittedAt(){return submittedAt;} public void setSubmittedAt(Instant v){submittedAt=v;}
    public Instant getReviewedAt(){return reviewedAt;} public void setReviewedAt(Instant v){reviewedAt=v;}
}
