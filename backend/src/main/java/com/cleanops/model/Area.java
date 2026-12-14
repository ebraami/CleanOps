package com.cleanops.model;

import jakarta.persistence.*;
import java.math.BigDecimal;
import java.util.UUID;

@Entity
@Table(name = "areas")
public class Area {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "company_id", nullable = false)
    private Company company;
    @OneToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "team_id", nullable = false, unique = true)
    private CleaningTeam team;
    @Column(name = "name", nullable = false, length = 150)
    private String name;
    @Column(name = "zone_code", nullable = true, length = 40)
    private String zoneCode;
    @Column(name = "center_latitude", nullable = false)
    private Double centerLatitude;
    @Column(name = "center_longitude", nullable = false)
    private Double centerLongitude;
    @Column(name = "coverage_radius_km", nullable = false)
    private BigDecimal coverageRadiusKm;
    @Column(name = "description", nullable = true, columnDefinition = "text")
    private String description;
    @Column(name = "active", nullable = false)
    private Boolean active = false;

    public Area() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public Company getCompany() { return company; }
    public void setCompany(Company value) { this.company = value; }
    public CleaningTeam getTeam() { return team; }
    public void setTeam(CleaningTeam value) { this.team = value; }
    public String getName() { return name; }
    public void setName(String value) { this.name = value; }
    public String getZoneCode() { return zoneCode; }
    public void setZoneCode(String value) { this.zoneCode = value; }
    public Double getCenterLatitude() { return centerLatitude; }
    public void setCenterLatitude(Double value) { this.centerLatitude = value; }
    public Double getCenterLongitude() { return centerLongitude; }
    public void setCenterLongitude(Double value) { this.centerLongitude = value; }
    public BigDecimal getCoverageRadiusKm() { return coverageRadiusKm; }
    public void setCoverageRadiusKm(BigDecimal value) { this.coverageRadiusKm = value; }
    public String getDescription() { return description; }
    public void setDescription(String value) { this.description = value; }
    public Boolean getActive() { return active; }
    public void setActive(Boolean value) { this.active = value; }
}
