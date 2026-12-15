package com.cleanops.model;

import jakarta.persistence.*;
import java.util.UUID;

@Entity
@Table(name = "locations")
public class Location {
    @Id
        @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false)
        @JoinColumn(name = "area_id", nullable = false)
    private Area area;
    @Column(name = "latitude", nullable = false)
    private Double latitude;
    @Column(name = "longitude", nullable = false)
    private Double longitude;
    @Column(name = "address_text", nullable = true, length = 255)
    private String addressText;

    public Location() {}
    public UUID getId() { return id; }
    public void setId(UUID value) { this.id = value; }
    public Area getArea() { return area; }
    public void setArea(Area value) { this.area = value; }
    public Double getLatitude() { return latitude; }
    public void setLatitude(Double value) { this.latitude = value; }
    public Double getLongitude() { return longitude; }
    public void setLongitude(Double value) { this.longitude = value; }
    public String getAddressText() { return addressText; }
    public void setAddressText(String value) { this.addressText = value; }
}
