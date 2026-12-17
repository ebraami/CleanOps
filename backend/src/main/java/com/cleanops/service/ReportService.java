package com.cleanops.service;

import com.cleanops.dto.CreateReportRequest;
import com.cleanops.dto.ReportResponse;
import com.cleanops.exception.ApiException;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.Area;
import com.cleanops.model.Category;
import com.cleanops.model.Image;
import com.cleanops.model.Location;
import com.cleanops.model.Priority;
import com.cleanops.model.Report;
import com.cleanops.model.ReportStatus;
import com.cleanops.model.Role;
import com.cleanops.model.SeverityLevel;
import com.cleanops.model.User;
import com.cleanops.repository.CategoryRepository;
import com.cleanops.repository.ImageRepository;
import com.cleanops.repository.LocationRepository;
import com.cleanops.repository.ReportRepository;
import com.cleanops.repository.UserRepository;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.net.URI;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.client.ClientHttpRequestFactory;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.client.RestClient;

/** Zero-loss Citizen report lifecycle: geo-routing, synchronous AI classification, and PENDING_AI backfill. */
@Service
public class ReportService {
    private final ReportRepository reports;
    private final UserRepository users;
    private final ImageRepository images;
    private final LocationRepository locations;
    private final CategoryRepository categories;
    private final GeoRoutingService routing;
    private final TransactionTemplate tx;
    private final RestClient ai;

    @Value("${supabase.url:}")
    String storageUrl;

    @Value("${supabase.storage-bucket:cleanops-media}")
    String bucket;

    @Value("${AI_SERVICE_URL:http://ai:8000}")
    String aiUrl;

    @Autowired
    public ReportService(
            ReportRepository reports,
            UserRepository users,
            ImageRepository images,
            LocationRepository locations,
            CategoryRepository categories,
            GeoRoutingService routing,
            PlatformTransactionManager txManager) {
        this(reports, users, images, locations, categories, routing, txManager,
                RestClient.builder().requestFactory(timeoutFactory()).build());
    }

    ReportService(
            ReportRepository reports,
            UserRepository users,
            ImageRepository images,
            LocationRepository locations,
            CategoryRepository categories,
            GeoRoutingService routing,
            PlatformTransactionManager txManager,
            RestClient aiClient) {
        this.reports = reports;
        this.users = users;
        this.images = images;
        this.locations = locations;
        this.categories = categories;
        this.routing = routing;
        this.tx = new TransactionTemplate(txManager);
        this.ai = aiClient;
    }

    public ReportResponse create(UUID uid, CreateReportRequest req) {
        User user = users.findById(uid).orElseThrow(ReportService::notFound);
        if (user.getRole() != Role.CITIZEN || user.getAccountStatus() != AccountStatus.ACTIVE) {
            throw forbidden();
        }
        checkPhoto(req.photoUrl());
        Area area = routing.route(req.latitude(), req.longitude());

        Report saved = tx.execute(status -> {
            Image image = new Image();
            image.setPhotoUrl(req.photoUrl());
            images.save(image);

            Location location = new Location();
            location.setArea(area);
            location.setLatitude(req.latitude());
            location.setLongitude(req.longitude());
            location.setAddressText(req.addressText());
            locations.save(location);

            Report report = new Report();
            report.setCitizen(user);
            report.setImage(image);
            report.setLocation(location);
            report.setDescription(req.description());
            report.setStatus(ReportStatus.SUBMITTED);
            return reports.save(report);
        });

        // Call AI outside DB transactions so row locks are never held on slow inference.
        AiResult result = callAi(req.photoUrl());
        tx.executeWithoutResult(status -> {
            Report locked = reports.findByIdForUpdate(saved.getId()).orElseThrow(ReportService::notFound);
            apply(locked, result);
        });
        return tx.execute(status -> view(reports.findDetailed(saved.getId()).orElseThrow(ReportService::notFound)));
    }

    public ReportResponse update(UUID uid, UUID id, UpdateReportRequest req) {
        requireActiveCitizen(uid);
        Report current = findOwnedOrThrow(id, uid);
        guard(current);

        String photo = req.photoUrl() == null ? current.getImage().getPhotoUrl() : req.photoUrl();
        checkPhoto(photo);

        double lat = req.latitude() == null ? current.getLocation().getLatitude() : req.latitude();
        double lon = req.longitude() == null ? current.getLocation().getLongitude() : req.longitude();
        Area area = (req.latitude() != null || req.longitude() != null)
                ? routing.route(lat, lon)
                : current.getLocation().getArea();
        boolean rerun = !photo.equals(current.getImage().getPhotoUrl());

        tx.executeWithoutResult(status -> {
            Report locked = reports.findByIdForUpdate(id).orElseThrow(ReportService::notFound);
            guard(locked);
            locked.getImage().setPhotoUrl(photo);
            locked.getLocation().setLatitude(lat);
            locked.getLocation().setLongitude(lon);
            locked.getLocation().setArea(area);
            if (req.addressText() != null) {
                locked.getLocation().setAddressText(req.addressText());
            }
            if (req.description() != null) {
                locked.setDescription(req.description());
            }
            if (rerun) {
                locked.setCategory(null);
                locked.setSeverityScore(null);
                locked.setSeverityLevel(null);
                locked.setPriority(null);
                locked.setStatus(ReportStatus.SUBMITTED);
            }
        });

        if (rerun) {
            AiResult aiResult = callAi(photo);
            tx.executeWithoutResult(status -> {
                Report locked = reports.findByIdForUpdate(id).orElseThrow(ReportService::notFound);
                if (locked.getStatus() == ReportStatus.SUBMITTED) {
                    apply(locked, aiResult);
                }
            });
        }
        return tx.execute(status -> view(reports.findDetailed(id).orElseThrow(ReportService::notFound)));
    }

    public ReportResponse cancel(UUID uid, UUID id) {
        requireActiveCitizen(uid);
        tx.executeWithoutResult(status -> {
            Report locked = findOwnedOrThrow(id, uid);
            guard(locked);
            locked.setStatus(ReportStatus.CANCELLED);
        });
        return tx.execute(status -> view(reports.findDetailed(id).orElseThrow(ReportService::notFound)));
    }

    @Scheduled(fixedDelayString = "${reports.ai-backfill-delay-ms:60000}")
    public void backfill() {
        List<Report> candidates = reports.findPendingAiWithImage(PageRequest.of(0, 100));
        for (Report candidate : candidates) {
            AiResult aiResult = callAi(candidate.getImage().getPhotoUrl());
            if (aiResult != null) {
                tx.executeWithoutResult(status -> {
                    Report locked = reports.findByIdForUpdate(candidate.getId()).orElse(null);
                    if (locked != null && locked.getStatus() == ReportStatus.PENDING_AI) {
                        apply(locked, aiResult);
                    }
                });
            }
        }
    }

    private void apply(Report report, AiResult aiResult) {
        if (aiResult == null) {
            if (report.getStatus() == ReportStatus.SUBMITTED) {
                report.setStatus(ReportStatus.PENDING_AI);
            }
            return;
        }
        report.setCategory(aiResult.category);
        report.setSeverityScore(aiResult.score);
        report.setSeverityLevel(aiResult.level);
        report.setPriority(aiResult.priority);
        if (report.getStatus() == ReportStatus.SUBMITTED || report.getStatus() == ReportStatus.PENDING_AI) {
            report.setStatus(ReportStatus.ANALYZED);
        }
    }

    private AiResult callAi(String url) {
        try {
            Map<?, ?> body = ai.post()
                    .uri(aiUrl.replaceAll("/+$", "") + "/api/v1/detect-url")
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("image_url", url))
                    .retrieve()
                    .body(Map.class);
            if (body == null
                    || !(body.get("severity") instanceof Map<?, ?> severity)
                    || !(severity.get("dominant_class") instanceof String dominantClass)
                    || dominantClass.isBlank()) {
                return null;
            }
            Category category = categories.findByActiveTrueOrderByNameAsc().stream()
                    .filter(c -> c.getName().equalsIgnoreCase(dominantClass))
                    .findFirst()
                    .orElse(null);
            if (category == null) {
                return null;
            }
            SeverityLevel level = SeverityLevel.valueOf(String.valueOf(severity.get("level")));
            BigDecimal score = new BigDecimal(String.valueOf(severity.get("score")));
            Priority priority = switch (level) {
                case CRITICAL -> Priority.URGENT;
                case HIGH -> Priority.HIGH;
                case MEDIUM -> Priority.NORMAL;
                case LOW -> Priority.LOW;
            };
            return new AiResult(category, score, level, priority);
        } catch (Exception e) {
            return null;
        }
    }

    private void checkPhoto(String value) {
        try {
            URI u = URI.create(value);
            URI b = URI.create(storageUrl.replaceAll("/+$", "") + "/storage/v1/object/public/" + bucket + "/");
            String rawPath = u.getRawPath();
            if (!"https".equalsIgnoreCase(u.getScheme())
                    || !"https".equalsIgnoreCase(b.getScheme())
                    || !Objects.equals(u.getHost(), b.getHost())
                    || u.getPort() != b.getPort()
                    || u.getUserInfo() != null
                    || rawPath == null
                    || rawPath.indexOf('%') >= 0
                    || rawPath.indexOf('\\') >= 0
                    || !u.normalize().getRawPath().startsWith(b.getRawPath())
                    || u.getQuery() != null
                    || u.getFragment() != null) {
                throw new IllegalArgumentException();
            }
        } catch (Exception e) {
            throw new ApiException(
                    "INVALID_PHOTO_URL",
                    HttpStatus.BAD_REQUEST,
                    "photoUrl must belong to configured Supabase public bucket");
        }
    }

    private Report findOwnedOrThrow(UUID id, UUID uid) {
        return reports.findOwned(id, uid).orElseThrow(() -> reports.existsById(id)
                ? new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Report belongs to another user")
                : notFound());
    }

    private void requireActiveCitizen(UUID uid) {
        User user = users.findById(uid).orElseThrow(ReportService::notFound);
        if (user.getRole() != Role.CITIZEN || user.getAccountStatus() != AccountStatus.ACTIVE) {
            throw forbidden();
        }
    }

    private static boolean editable(ReportStatus status) {
        return status == ReportStatus.SUBMITTED
                || status == ReportStatus.ANALYZED
                || status == ReportStatus.PENDING_AI;
    }

    private static void guard(Report report) {
        if (!editable(report.getStatus())) {
            throw new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, "Report is no longer editable");
        }
    }

    private static ApiException forbidden() {
        return new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, "Active citizens only");
    }

    private static ApiException notFound() {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Report not found");
    }

    private ReportResponse view(Report r) {
        Location l = r.getLocation();
        Area a = l.getArea();
        return new ReportResponse(
                r.getId(),
                r.getStatus().name(),
                r.getCategory() == null ? null : r.getCategory().getName(),
                r.getSeverityScore(),
                r.getSeverityLevel() == null ? null : r.getSeverityLevel().name(),
                r.getPriority() == null ? null : r.getPriority().name(),
                r.getImage().getPhotoUrl(),
                r.getDescription(),
                new ReportResponse.LocationView(a.getId(), a.getName(), l.getLatitude(), l.getLongitude(), l.getAddressText()),
                r.getCreatedAt(),
                r.getResolvedAt());
    }

    private static ClientHttpRequestFactory timeoutFactory() {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofSeconds(2));
        factory.setReadTimeout(Duration.ofSeconds(9));
        return factory;
    }

    public record UpdateReportRequest(
            @DecimalMin("-90") @DecimalMax("90") Double latitude,
            @DecimalMin("-180") @DecimalMax("180") Double longitude,
            @Size(max = 255) String addressText,
            @Size(max = 2048) String photoUrl,
            @Size(max = 2000) String description) {}

    private record AiResult(Category category, BigDecimal score, SeverityLevel level, Priority priority) {}
}
