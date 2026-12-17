package com.cleanops.service;

import com.cleanops.exception.ApiException;
import com.cleanops.model.Area;
import com.cleanops.repository.AreaRepository;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.Comparator;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** Haversine geo-router selecting the nearest active Area covering a report coordinate. */
@Service
public class GeoRoutingService {
    private static final double EARTH_KM = 6371.0088;

    private final AreaRepository areas;

    public GeoRoutingService(AreaRepository areas) {
        this.areas = areas;
    }

    public Area route(double lat, double lon) {
        return areas.findActiveRoutingAreas().stream()
                .map(area -> new Candidate(area, distance(lat, lon, area)))
                .filter(c -> c.km <= c.area.getCoverageRadiusKm().doubleValue())
                .min(Comparator.comparingDouble((Candidate c) -> c.km)
                        .thenComparing(
                                c -> c.area.getZoneCode() == null ? "" : c.area.getZoneCode(),
                                Comparator.reverseOrder())
                        .thenComparing(c -> c.area.getId().toString()))
                .map(c -> c.area)
                .orElseThrow(() -> new ApiException(
                        "AREA_NOT_SERVED",
                        HttpStatus.UNPROCESSABLE_ENTITY,
                        "area / region not served yet"));
    }

    private static double distance(double lat, double lon, Area area) {
        double p1 = Math.toRadians(lat);
        double p2 = Math.toRadians(area.getCenterLatitude());
        double dp = p2 - p1;
        double dl = Math.toRadians(area.getCenterLongitude() - lon);
        double h = Math.sin(dp / 2) * Math.sin(dp / 2)
                + Math.cos(p1) * Math.cos(p2) * Math.sin(dl / 2) * Math.sin(dl / 2);
        return BigDecimal.valueOf(2 * EARTH_KM * Math.asin(Math.sqrt(Math.min(1, h))))
                .setScale(4, RoundingMode.HALF_UP)
                .doubleValue();
    }

    private record Candidate(Area area, double km) {}
}
