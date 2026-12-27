package com.cleanops.controller;

import com.cleanops.dto.CreateReportRequest;
import com.cleanops.dto.ReportResponse;
import com.cleanops.exception.ApiException;
import com.cleanops.service.ReportService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** AC-10 and AC-12 Citizen report submission, pre-assignment edit, and cancellation. */
@RestController
@RequestMapping("/api/v1/reports")
public class ReportController {
    private final ReportService service;

    public ReportController(ReportService service) {
        this.service = service;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public ReportResponse create(
            @AuthenticationPrincipal UUID uid,
            @Valid @RequestBody CreateReportRequest req) {
        return service.create(requireUid(uid), req);
    }

    @PatchMapping("/{id}")
    public ReportResponse update(
            @AuthenticationPrincipal UUID uid,
            @PathVariable UUID id,
            @Valid @RequestBody ReportService.UpdateReportRequest req) {
        return service.update(requireUid(uid), id, req);
    }

    @DeleteMapping("/{id}")
    public ReportResponse cancel(
            @AuthenticationPrincipal UUID uid,
            @PathVariable UUID id) {
        return service.cancel(requireUid(uid), id);
    }

    private static UUID requireUid(UUID uid) {
        if (uid == null) {
            throw new ApiException("UNAUTHORIZED", HttpStatus.UNAUTHORIZED, "Authentication required");
        }
        return uid;
    }
}
