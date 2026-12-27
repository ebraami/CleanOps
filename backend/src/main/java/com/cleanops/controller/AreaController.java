package com.cleanops.controller;

import com.cleanops.exception.ApiException;
import com.cleanops.model.*;
import com.cleanops.repository.AreaRepository;
import com.cleanops.repository.CleaningTeamRepository;
import com.cleanops.repository.UserRepository;
import java.math.BigDecimal;
import java.util.Comparator;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** 1:1 paired Areas: listing, creation and update (BE-3A). Activation happens via the team. */
@RestController
@RequestMapping("/api/v1/areas")
public class AreaController {
    private final UserRepository users;
    private final CleaningTeamRepository teams;
    private final AreaRepository areas;

    public AreaController(UserRepository users, CleaningTeamRepository teams, AreaRepository areas) {
        this.users = users;
        this.teams = teams;
        this.areas = areas;
    }

    @GetMapping
    @Transactional(readOnly = true)
    public List<AreaResponse> list(Authentication authentication) {
        User caller = currentUser(authentication);
        List<Area> result = switch (caller.getRole()) {
            case COMPANY_MANAGER -> areas.findByCompany_Id(companyOf(caller).getId());
            case OPERATIONS_MANAGER -> teams.findByOperationsManager_Id(caller.getId())
                    .flatMap(t -> areas.findByTeam_Id(t.getId())).stream().toList();
            default -> throw forbidden("Only company and operations managers can list areas");
        };
        return result.stream()
                .sorted(Comparator.comparing(Area::getName, Comparator.nullsLast(String.CASE_INSENSITIVE_ORDER)))
                .map(AreaResponse::from)
                .toList();
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public AreaResponse create(Authentication authentication, @RequestBody CreateAreaRequest body) {
        User caller = requireManager(authentication);
        Company company = companyOf(caller);
        if (body.teamId() == null) throw validation("teamId is required");
        String name = requireText(body.name(), "name", 150);
        if (body.centerLatitude() == null) throw validation("centerLatitude is required");
        if (body.centerLongitude() == null) throw validation("centerLongitude is required");
        if (body.coverageRadiusKm() == null) throw validation("coverageRadiusKm is required");
        double lat = checkLatitude(body.centerLatitude());
        double lon = checkLongitude(body.centerLongitude());
        BigDecimal radius = checkRadius(body.coverageRadiusKm());
        String zoneCode = optionalBounded(body.zoneCode(), "zoneCode", 40);
        String description = optionalBounded(body.description(), "description", 2000);

        CleaningTeam team = teams.findByIdForUpdate(body.teamId())
                .filter(t -> t.getCompany() != null && t.getCompany().getId().equals(company.getId()))
                .orElseThrow(() -> notFound("Team not found"));
        if (areas.findByTeam_Id(team.getId()).isPresent()) {
            throw new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, "The team already has a paired area");
        }

        Area area = new Area();
        area.setCompany(company);
        area.setTeam(team);
        area.setName(name);
        area.setZoneCode(zoneCode);
        area.setCenterLatitude(lat);
        area.setCenterLongitude(lon);
        area.setCoverageRadiusKm(radius);
        area.setDescription(description);
        area.setActive(false);
        areas.saveAndFlush(area);
        return AreaResponse.from(area);
    }

    @PatchMapping("/{areaId}")
    @Transactional
    public AreaResponse update(Authentication authentication, @PathVariable UUID areaId,
                               @RequestBody UpdateAreaRequest body) {
        User caller = requireManager(authentication);
        UUID companyId = companyOf(caller).getId();
        Area area = areas.findByIdForUpdate(areaId)
                .filter(a -> a.getCompany() != null && a.getCompany().getId().equals(companyId))
                .orElseThrow(() -> notFound("Area not found"));

        if (body.name() != null) area.setName(requireText(body.name(), "name", 150));
        if (body.zoneCode() != null) area.setZoneCode(optionalBounded(body.zoneCode(), "zoneCode", 40));
        if (body.centerLatitude() != null) area.setCenterLatitude(checkLatitude(body.centerLatitude()));
        if (body.centerLongitude() != null) area.setCenterLongitude(checkLongitude(body.centerLongitude()));
        if (body.coverageRadiusKm() != null) area.setCoverageRadiusKm(checkRadius(body.coverageRadiusKm()));
        if (body.description() != null) area.setDescription(optionalBounded(body.description(), "description", 2000));
        areas.save(area);
        return AreaResponse.from(area);
    }

    private static double checkLatitude(Double value) {
        if (value.isNaN() || value < -90 || value > 90) throw validation("centerLatitude must be between -90 and 90");
        return value;
    }

    private static double checkLongitude(Double value) {
        if (value.isNaN() || value < -180 || value > 180) throw validation("centerLongitude must be between -180 and 180");
        return value;
    }

    private static BigDecimal checkRadius(BigDecimal value) {
        BigDecimal min = new BigDecimal("0.001");
        BigDecimal max = new BigDecimal("99999.999");
        if (value.compareTo(min) < 0 || value.compareTo(max) > 0) {
            throw validation("coverageRadiusKm must be between 0.001 and 99999.999");
        }
        return value.setScale(3, java.math.RoundingMode.HALF_UP);
    }

    private User requireManager(Authentication authentication) {
        User caller = currentUser(authentication);
        if (caller.getRole() != Role.COMPANY_MANAGER) {
            throw forbidden("Only the Company Manager can manage areas");
        }
        return caller;
    }

    private User currentUser(Authentication authentication) {
        UUID id;
        try {
            id = UUID.fromString(authentication.getName());
        } catch (RuntimeException ex) {
            throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Invalid user identity");
        }
        return users.findById(id).orElseThrow(() -> notFound("User not found"));
    }

    private static Company companyOf(User caller) {
        if (caller.getCompany() == null) throw notFound("No company is linked to this account");
        return caller.getCompany();
    }

    private static String requireText(String value, String field, int maxLength) {
        if (value == null || value.isBlank()) throw validation(field + " is required");
        String trimmed = value.trim();
        if (trimmed.length() > maxLength) {
            throw validation(field + " must be at most " + maxLength + " characters");
        }
        return trimmed;
    }

    private static String optionalBounded(String value, String field, int maxLength) {
        if (value == null) return null;
        String trimmed = value.trim();
        if (trimmed.isEmpty()) return null;
        if (trimmed.length() > maxLength) {
            throw validation(field + " must be at most " + maxLength + " characters");
        }
        return trimmed;
    }

    private static ApiException validation(String detail) {
        return new ApiException("VALIDATION_ERROR", HttpStatus.BAD_REQUEST, detail);
    }

    private static ApiException notFound(String detail) {
        return new ApiException("NOT_FOUND", HttpStatus.NOT_FOUND, detail);
    }

    private static ApiException forbidden(String detail) {
        return new ApiException("FORBIDDEN", HttpStatus.FORBIDDEN, detail);
    }

    public record CreateAreaRequest(UUID teamId, String name, String zoneCode, Double centerLatitude,
                                    Double centerLongitude, BigDecimal coverageRadiusKm, String description) {}

    public record UpdateAreaRequest(String name, String zoneCode, Double centerLatitude,
                                    Double centerLongitude, BigDecimal coverageRadiusKm, String description) {}

    public record AreaResponse(UUID id, UUID companyId, UUID teamId, String name, String zoneCode,
                               Double centerLatitude, Double centerLongitude, BigDecimal coverageRadiusKm,
                               String description, boolean active) {
        static AreaResponse from(Area a) {
            return new AreaResponse(a.getId(), a.getCompany().getId(), a.getTeam().getId(), a.getName(),
                    a.getZoneCode(), a.getCenterLatitude(), a.getCenterLongitude(), a.getCoverageRadiusKm(),
                    a.getDescription(), Boolean.TRUE.equals(a.getActive()));
        }
    }
}