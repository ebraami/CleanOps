package com.cleanops.service;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.content;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withStatus;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

import com.cleanops.dto.CreateReportRequest;
import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.*;
import java.math.BigDecimal;
import java.util.*;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.data.domain.Pageable;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.SimpleTransactionStatus;
import org.springframework.web.client.RestClient;

class ReportServiceTest {
    private static final UUID CITIZEN_ID = UUID.randomUUID();
    private static final UUID REPORT_ID = UUID.randomUUID();
    private static final String PHOTO = "https://cleanops.supabase.co/storage/v1/object/public/cleanops-media/cleanops/reports/citizen/photo.jpg";

    @Test
    void persistsBeforeAiAndReturnsAnalyzedReportOnSuccess() {
        Fixture f = fixture();
        f.server.expect(requestTo("http://ai.test/api/v1/detect-url"))
                .andExpect(content().json("{\"image_url\":\"" + PHOTO + "\"}"))
                .andRespond(withSuccess("""
                        {"severity":{"score":7.4,"level":"HIGH","dominant_class":"plastic"}}
                        """, MediaType.APPLICATION_JSON));

        var response = f.service.create(CITIZEN_ID, request());

        assertEquals("ANALYZED", response.status());
        assertEquals("Plastic", response.categoryName());
        assertEquals(new BigDecimal("7.4"), response.severityScore());
        assertEquals("HIGH", response.severityLevel());
        assertEquals("HIGH", response.priority());
        f.server.verify();
        verify(f.reports).save(argThat(r -> r.getStatus() == ReportStatus.SUBMITTED));
        verify(f.reports).findByIdForUpdate(REPORT_ID);
    }

    @Test
    void keepsReportAndReturnsPendingAiWhenAiFails() {
        Fixture f = fixture();
        f.server.expect(requestTo("http://ai.test/api/v1/detect-url"))
                .andRespond(withStatus(HttpStatus.SERVICE_UNAVAILABLE));

        var response = f.service.create(CITIZEN_ID, request());

        assertEquals("PENDING_AI", response.status());
        assertNull(response.categoryName());
        assertNull(response.severityScore());
        assertNull(response.severityLevel());
        assertNull(response.priority());
        f.server.verify();
    }

    @Test
    void mapsNoWasteOrUnmappedAiClassToPendingAi() {
        Fixture f = fixture();
        f.server.expect(requestTo("http://ai.test/api/v1/detect-url"))
                .andRespond(withSuccess("""
                        {"severity":{"score":0.0,"level":"LOW","dominant_class":null}}
                        """, MediaType.APPLICATION_JSON));

        assertEquals("PENDING_AI", f.service.create(CITIZEN_ID, request()).status());
        f.server.verify();
    }

    @Test
    void rejectsPhotoFromAnotherHostBeforeRoutingOrDatabaseWrites() {
        Fixture f = fixture();
        var badRequest = new CreateReportRequest(30.0, 31.0, "Cairo", "https://attacker.test/storage/v1/object/public/cleanops-media/x.jpg", null);

        ApiException error = assertThrows(ApiException.class, () -> f.service.create(CITIZEN_ID, badRequest));

        assertEquals("INVALID_PHOTO_URL", error.getCode());
        assertEquals(HttpStatus.BAD_REQUEST, error.getStatus());
        verifyNoInteractions(f.routing, f.images, f.locations);
        verify(f.reports, never()).save(any());
    }

    @Test
    void reportsUnsupportedAreaAs422BeforeSavingAnything() {
        Fixture f = fixture();
        when(f.routing.route(30.0, 31.0)).thenThrow(new ApiException("AREA_NOT_SERVED", HttpStatus.UNPROCESSABLE_ENTITY, "area / region not served yet"));

        ApiException error = assertThrows(ApiException.class, () -> f.service.create(CITIZEN_ID, request()));

        assertEquals("AREA_NOT_SERVED", error.getCode());
        assertEquals(HttpStatus.UNPROCESSABLE_ENTITY, error.getStatus());
        verifyNoInteractions(f.images, f.locations);
        verify(f.reports, never()).save(any());
    }

    @Test
    void refusesToEditReportAfterItHasBeenAssigned() {
        Fixture f = fixture();
        Report assigned = new Report();
        assigned.setStatus(ReportStatus.ASSIGNED);
        when(f.users.findById(CITIZEN_ID)).thenReturn(Optional.of(activeCitizen()));
        when(f.reports.findOwned(REPORT_ID, CITIZEN_ID)).thenReturn(Optional.of(assigned));

        ApiException error = assertThrows(ApiException.class,
                () -> f.service.update(CITIZEN_ID, REPORT_ID, new ReportService.UpdateReportRequest(null, null, null, null, "changed")));

        assertEquals("STATE_CONFLICT", error.getCode());
        assertEquals(HttpStatus.CONFLICT, error.getStatus());
        verify(f.reports, never()).findByIdForUpdate(any());
    }

    @Test
    void refusesToCancelReportAfterItHasBeenAssigned() {
        Fixture f = fixture();
        Report assigned = new Report();
        assigned.setStatus(ReportStatus.ASSIGNED);
        when(f.users.findById(CITIZEN_ID)).thenReturn(Optional.of(activeCitizen()));
        when(f.reports.findOwned(REPORT_ID, CITIZEN_ID)).thenReturn(Optional.of(assigned));

        ApiException error = assertThrows(ApiException.class, () -> f.service.cancel(CITIZEN_ID, REPORT_ID));

        assertEquals("STATE_CONFLICT", error.getCode());
        assertEquals(HttpStatus.CONFLICT, error.getStatus());
        verify(f.reports, never()).findByIdForUpdate(any());
    }

    @Test
    void coordinateEditReroutesWithoutRerunningAi() {
        Fixture f = fixture();
        f.report.setStatus(ReportStatus.ANALYZED);
        when(f.users.findById(CITIZEN_ID)).thenReturn(Optional.of(activeCitizen()));
        when(f.reports.findOwned(REPORT_ID, CITIZEN_ID)).thenReturn(Optional.of(f.report));
        Area newArea = new Area();
        newArea.setId(UUID.randomUUID());
        newArea.setName("New zone");
        when(f.routing.route(30.2, 31.2)).thenReturn(newArea);

        var response = f.service.update(CITIZEN_ID, REPORT_ID,
                new ReportService.UpdateReportRequest(30.2, 31.2, null, null, null));

        assertEquals("ANALYZED", response.status());
        assertEquals("New zone", response.location().areaName());
        assertEquals(30.2, response.location().latitude());
        f.server.verify();
    }

    @Test
    void distinguishesCrossUserReportFromMissingReport() {
        Fixture f = fixture();
        when(f.users.findById(CITIZEN_ID)).thenReturn(Optional.of(activeCitizen()));
        when(f.reports.existsById(REPORT_ID)).thenReturn(true, false);

        ApiException otherOwner = assertThrows(ApiException.class, () -> f.service.cancel(CITIZEN_ID, REPORT_ID));
        ApiException missing = assertThrows(ApiException.class, () -> f.service.cancel(CITIZEN_ID, REPORT_ID));

        assertEquals(HttpStatus.FORBIDDEN, otherOwner.getStatus());
        assertEquals("FORBIDDEN", otherOwner.getCode());
        assertEquals(HttpStatus.NOT_FOUND, missing.getStatus());
        assertEquals("NOT_FOUND", missing.getCode());
    }

    @Test
    void scheduledBackfillRetriesPendingReportAndAnalyzesIt() {
        Fixture f = fixture();
        f.report.setStatus(ReportStatus.PENDING_AI);
        when(f.reports.findPendingAiWithImage(any(Pageable.class))).thenReturn(List.of(f.report));
        f.server.expect(requestTo("http://ai.test/api/v1/detect-url"))
                .andRespond(withSuccess("""
                        {"severity":{"score":2.0,"level":"LOW","dominant_class":"Plastic"}}
                        """, MediaType.APPLICATION_JSON));

        f.service.backfill();

        assertEquals(ReportStatus.ANALYZED, f.report.getStatus());
        assertEquals("Plastic", f.report.getCategory().getName());
        f.server.verify();
    }

    @Test
    void scheduledBackfillDoesNotOverwriteReportCancelledDuringAiCall() {
        Fixture f = fixture();
        Report pendingSnapshot = new Report();
        pendingSnapshot.setId(REPORT_ID);
        pendingSnapshot.setStatus(ReportStatus.PENDING_AI);
        pendingSnapshot.setImage(f.report.getImage());
        f.report.setStatus(ReportStatus.CANCELLED);
        when(f.reports.findPendingAiWithImage(any(Pageable.class))).thenReturn(List.of(pendingSnapshot));
        f.server.expect(requestTo("http://ai.test/api/v1/detect-url"))
                .andRespond(withSuccess("""
                        {"severity":{"score":2.0,"level":"LOW","dominant_class":"Plastic"}}
                        """, MediaType.APPLICATION_JSON));

        f.service.backfill();

        assertEquals(ReportStatus.CANCELLED, f.report.getStatus());
        assertNull(f.report.getCategory());
        f.server.verify();
    }

    private Fixture fixture() {
        ReportRepository reports = mock(ReportRepository.class);
        UserRepository users = mock(UserRepository.class);
        ImageRepository images = mock(ImageRepository.class);
        LocationRepository locations = mock(LocationRepository.class);
        CategoryRepository categories = mock(CategoryRepository.class);
        GeoRoutingService routing = mock(GeoRoutingService.class);
        PlatformTransactionManager transactionManager = mock(PlatformTransactionManager.class);
        when(transactionManager.getTransaction(any())).thenAnswer(ignored -> new SimpleTransactionStatus());

        User citizen = activeCitizen();
        when(users.findById(CITIZEN_ID)).thenReturn(Optional.of(citizen));

        Area area = new Area();
        area.setId(UUID.randomUUID());
        area.setName("Downtown");
        area.setCenterLatitude(30.0);
        area.setCenterLongitude(31.0);
        area.setCoverageRadiusKm(BigDecimal.TEN);
        when(routing.route(30.0, 31.0)).thenReturn(area);

        Category plastic = new Category();
        plastic.setId(UUID.randomUUID());
        plastic.setName("Plastic");
        plastic.setActive(true);
        when(categories.findByActiveTrueOrderByNameAsc()).thenReturn(List.of(plastic));

        Image image = new Image();
        image.setPhotoUrl(PHOTO);
        Location location = new Location();
        location.setArea(area);
        location.setLatitude(30.0);
        location.setLongitude(31.0);
        Report report = new Report();
        report.setId(REPORT_ID);
        report.setCitizen(citizen);
        report.setImage(image);
        report.setLocation(location);
        when(reports.save(any(Report.class))).thenAnswer(invocation -> {
            Report saved = invocation.getArgument(0);
            saved.setId(REPORT_ID);
            return saved;
        });
        when(reports.findByIdForUpdate(REPORT_ID)).thenReturn(Optional.of(report));
        when(reports.findDetailed(REPORT_ID)).thenReturn(Optional.of(report));

        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        ReportService service = new ReportService(reports, users, images, locations, categories, routing, transactionManager, builder.build());
        ReflectionTestUtils.setField(service, "storageUrl", "https://cleanops.supabase.co");
        ReflectionTestUtils.setField(service, "bucket", "cleanops-media");
        ReflectionTestUtils.setField(service, "aiUrl", "http://ai.test");
        return new Fixture(service, server, reports, users, images, locations, routing, report);
    }

    private User activeCitizen() { User citizen = new User(); citizen.setId(CITIZEN_ID); citizen.setRole(Role.CITIZEN); citizen.setAccountStatus(AccountStatus.ACTIVE); return citizen; }

    private CreateReportRequest request() {
        return new CreateReportRequest(30.0, 31.0, "Cairo", PHOTO, "Waste near the road");
    }

    private record Fixture(ReportService service, MockRestServiceServer server, ReportRepository reports, UserRepository users,
            ImageRepository images, LocationRepository locations, GeoRoutingService routing, Report report) {}
}
