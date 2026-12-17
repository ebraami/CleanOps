package com.cleanops.service;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

import com.cleanops.exception.ApiException;
import com.cleanops.model.Area;
import com.cleanops.repository.AreaRepository;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class GeoRoutingServiceTest {
    @Test
    void selectsNearestAreaWithinRadius() {
        AreaRepository repo = mock(AreaRepository.class);
        Area near = area(30, 31, 20);
        Area far = area(30.1, 31, 20);
        when(repo.findActiveRoutingAreas()).thenReturn(List.of(far, near));

        assertSame(near, new GeoRoutingService(repo).route(30, 31));
    }

    @Test
    void throwsAreaNotServedWithoutCoverage() {
        AreaRepository repo = mock(AreaRepository.class);
        when(repo.findActiveRoutingAreas()).thenReturn(List.of(area(0, 0, 1)));

        ApiException ex = assertThrows(ApiException.class, () -> new GeoRoutingService(repo).route(30, 31));
        assertEquals("AREA_NOT_SERVED", ex.getCode());
    }

    @Test
    void resolvesRoundedDistanceTieByZoneDescendingThenAreaIdAscending() {
        AreaRepository repo = mock(AreaRepository.class);
        Area zoneA = area(30.01, 31, 10);
        Area zoneB = area(29.99, 31, 10);
        zoneA.setId(UUID.fromString("00000000-0000-0000-0000-000000000002"));
        zoneB.setId(UUID.fromString("00000000-0000-0000-0000-000000000001"));
        zoneA.setZoneCode("A");
        zoneB.setZoneCode("B");
        when(repo.findActiveRoutingAreas()).thenReturn(List.of(zoneA, zoneB));

        assertSame(zoneB, new GeoRoutingService(repo).route(30, 31));
    }

    @Test
    void ordersAreaIdsLikeDatabaseWhenUuidHighBitIsSet() {
        AreaRepository repo = mock(AreaRepository.class);
        Area high = area(30.01, 31, 10);
        Area low = area(29.99, 31, 10);
        high.setId(UUID.fromString("80000000-0000-0000-0000-000000000000"));
        low.setId(UUID.fromString("7fffffff-ffff-ffff-ffff-ffffffffffff"));
        high.setZoneCode("A");
        low.setZoneCode("A");
        when(repo.findActiveRoutingAreas()).thenReturn(List.of(high, low));

        assertSame(low, new GeoRoutingService(repo).route(30, 31));
    }

    private Area area(double lat, double lon, double radius) {
        Area a = new Area();
        a.setId(UUID.randomUUID());
        a.setCenterLatitude(lat);
        a.setCenterLongitude(lon);
        a.setCoverageRadiusKm(BigDecimal.valueOf(radius));
        a.setZoneCode("Z");
        return a;
    }
}
