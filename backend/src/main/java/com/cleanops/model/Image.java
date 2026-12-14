package com.cleanops.model;

import jakarta.persistence.*;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "images")
public class Image {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @Column(name = "photo_url", nullable = false, columnDefinition = "text")
    private String photoUrl;
    @Column(name = "uploaded_at", nullable = false)
    private Instant uploadedAt = Instant.now();

    public Image() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public String getPhotoUrl() { return photoUrl; }
    public void setPhotoUrl(String value) { this.photoUrl = value; }
    public Instant getUploadedAt() { return uploadedAt; }
    public void setUploadedAt(Instant value) { this.uploadedAt = value; }
}
