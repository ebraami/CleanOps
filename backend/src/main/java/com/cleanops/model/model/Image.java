package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;

@Entity
@Table(name = "images")
public class Image {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "report_id", nullable = false)
    private Report report;
    @Column(name = "storage_url", nullable = false, columnDefinition = "text")
    private String storageUrl;
    @Column(name = "image_type", nullable = false, length = 20)
    private String imageType;
    @Column(name = "uploaded_at", nullable = false, updatable = false)
    private Instant uploadedAt;

    @PrePersist
    void init() {
        if (uploadedAt == null)
            uploadedAt = Instant.now();
    }

    public Image() {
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

    public String getStorageUrl() {
        return storageUrl;
    }

    public void setStorageUrl(String v) {
        storageUrl = v;
    }

    public String getImageType() {
        return imageType;
    }

    public void setImageType(String v) {
        imageType = v;
    }

    public Instant getUploadedAt() {
        return uploadedAt;
    }

    public void setUploadedAt(Instant v) {
        uploadedAt = v;
    }
}
