package com.cleanops.controller;

import com.cleanops.dto.UploadGrantRequest;
import com.cleanops.dto.UploadGrantResponse;
import com.cleanops.service.StorageGrantService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** ADR-004 scoped Supabase Storage upload-grant endpoint. */
@RestController
@RequestMapping("/api/v1/storage")
public class StorageController {
    private final StorageGrantService service;

    public StorageController(StorageGrantService service) {
        this.service = service;
    }

    @PostMapping("/upload-grant")
    public UploadGrantResponse grant(
            @AuthenticationPrincipal UUID userId,
            @Valid @RequestBody UploadGrantRequest request) {
        return service.createGrant(userId, request);
    }
}
