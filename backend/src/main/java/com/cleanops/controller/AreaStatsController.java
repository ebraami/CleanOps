
package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.AreaRepository;
import com.cleanops.repository.ReportRepository;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Duration;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** AC-20 citizen area statistics, following q1_5_area_stats_payload in docs/analytics/kpi_queries.sql. */
@RestController
@RequestMapping("/api/v1/stats/area")
public class AreaStatsController {
    private final AreaRepository areas;
    private final ReportRepository reports;

    public AreaStatsController(AreaRepository areas, ReportRepository reports) {
        this.areas = areas;
        this.reports = reports;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public AreaStats stats(Authentication authentication, @RequestParam(required = false) UUID areaId) {
        List<Report> all = reports.findAll();
        Area area = areaId != null
                ? areas.findById(areaId)
                        .filter(a -> Boolean.TRUE.equals(a.getActive()))
                        .orElseThrow(AreaStatsController::notFound)
                : defaultArea(UUID.fromString(authentication.getName()), all);

        List<Report> counted = all.stream()
                .filter(r -> r.getLocation().getArea().getId().equals(area.getId()))
                .filter(r -> r.getStatus() != ReportStatus.CANCELLED)
                .toList();
        long total = counted.size();
        List<Report> resolved = counted.stream()
                .filter(r -> r.getStatus() == ReportStatus.RESOLVED)
                .toList();

        double avgHours = resolved.stream()
                .filter(r -> r.getResolvedAt() != null && !r.getResolvedAt().isBefore(r.getCreatedAt()))
                .mapToDouble(r -> Duration.between(r.getCreatedAt(), r.getResolvedAt()).toMillis() / 3_600_000.0)
                .average()
                .orElse(0);

        List<CategoryStat> topCategories = counted.stream()
                .map(r -> r.getCategory() == null ? "UNCLASSIFIED" : r.getCategory().getName())
                .collect(Collectors.groupingBy(Function.identity(), Collectors.counting()))
                .entrySet().stream()
                .map(e -> new CategoryStat(e.getKey(), e.getValue(), percent(e.getValue(), total)))
                .sorted(Comparator.comparingLong(CategoryStat::reportCount).reversed()
                        .thenComparing(CategoryStat::categoryName))
                .toList();

        return new AreaStats(area.getId(), area.getName(), total, resolved.size(), total - resolved.size(),
                percent(resolved.size(), total), round(avgHours), topCategories);
    }

    /** Area of the caller's latest report, otherwise the first active area by name. */
    private Area defaultArea(UUID callerId, List<Report> all) {
        return all.stream()
                .filter(r -> r.getCitizen() != null && r.getCitizen().getId().equals(callerId))
                .filter(r -> r.getLocation() != null && r.getLocation().getArea() != null
                        && Boolean.TRUE.equals(r.getLocation().getArea().getActive()))
                .max(Comparator.comparing(Report::getCreatedAt))
                .map(r -> r.getLocation().getArea())
                .or(() -> areas.findAll().stream()
                        .filter(a -> Boolean.TRUE.equals(a.getActive()))
                        .min(Comparator.comparing(Area::getName).thenComparing(Area::getId)))
                .orElseThrow(AreaStatsController::notFound);
    }

    private static BigDecimal percent(long part, long total) {
        return round(total == 0 ? 0 : 100.0 * part / total);
    }

    private static BigDecimal round(double value) {
        return BigDecimal.valueOf(value).setScale(2, RoundingMode.HALF_UP);
    }

    private static ApiException notFound() {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, "Area not found");
    }

    public record AreaStats(UUID areaId, String areaName, long totalReports, long resolvedReports,
                            long activeReports, BigDecimal resolutionRatePct, BigDecimal avgCleanupHours,
                            List<CategoryStat> topCategories) {}

    public record CategoryStat(String categoryName, long reportCount, BigDecimal sharePct) {}
}
