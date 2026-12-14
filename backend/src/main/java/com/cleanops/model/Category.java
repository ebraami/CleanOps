package com.cleanops.model;

import jakarta.persistence.*;
import java.util.UUID;

@Entity
@Table(name = "categories")
public class Category {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @Column(name = "name", nullable = false, length = 100, unique = true)
    private String name;
    @Column(name = "description", nullable = true, columnDefinition = "text")
    private String description;
    @Column(name = "active", nullable = false)
    private Boolean active = true;

    public Category() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public String getName() { return name; }
    public void setName(String value) { this.name = value; }
    public String getDescription() { return description; }
    public void setDescription(String value) { this.description = value; }
    public Boolean getActive() { return active; }
    public void setActive(Boolean value) { this.active = value; }
}
