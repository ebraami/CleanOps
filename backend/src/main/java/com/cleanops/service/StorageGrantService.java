package com.cleanops.service;

import com.cleanops.dto.UploadGrantRequest;
import com.cleanops.dto.UploadGrantResponse;
import com.cleanops.exception.ApiException;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.AssignmentStatus;
import com.cleanops.model.Role;
import com.cleanops.model.User;
import com.cleanops.repository.AssignmentRepository;
import com.cleanops.repository.UserRepository;
import java.net.URI;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;

/** Issues scoped Supabase Storage upload grants for Citizen BEFORE and Cleaner AFTER photos. */
@Service
public class StorageGrantService {
    private final UserRepository users;
    private final AssignmentRepository assignments;
    private final RestClient http;

    @Value("${supabase.url:}")
    private String supabaseUrl = "";

    @Value("${supabase.service-role-key:}")
    private String serviceKey = "";

    @Value("${supabase.storage-bucket:cleanops-media}")
    private String bucket = "cleanops-media";

    @Value("${app.storage.grant-ttl-seconds:120}")
    private long ttl = 120;

    @Autowired
    public StorageGrantService(UserRepository users, AssignmentRepository assignments) {
        this(users, assignments, buildHttpClient());
    }

    private static RestClient buildHttpClient() {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(5_000);
        factory.setReadTimeout(10_000);
        return RestClient.builder().requestFactory(factory).build();
    }

    StorageGrantService(UserRepository users, AssignmentRepository assignments, RestClient http) {
        this.users = users;
        this.assignments = assignments;
        this.http = http;
    }

    public UploadGrantResponse createGrant(UUID uid, UploadGrantRequest req) {
        User user = users.findById(uid)
                .orElseThrow(() -> err("NOT_FOUND", HttpStatus.NOT_FOUND, "User not found"));
        if (user.getAccountStatus() != AccountStatus.ACTIVE) {
            throw forbidden();
        }

        boolean before = "REPORT_BEFORE".equals(req.purpose());
        String root;
        if (before && user.getRole() == Role.CITIZEN) {
            root = "cleanops/reports/" + uid + "/";
        } else if (!before && user.getRole() == Role.TEAM_MEMBER
                && req.assignmentId() != null
                && assignments.findActiveAssignmentForMember(req.assignmentId(), uid, AssignmentStatus.CANCELLED)
                        .filter(a -> a.getStatus() == AssignmentStatus.IN_PROGRESS)
                        .filter(a -> a.getTeam() != null && Boolean.TRUE.equals(a.getTeam().getActive()))
                        .filter(a -> a.getTeam().getCompany() == null || Boolean.TRUE.equals(a.getTeam().getCompany().getActive()))
                        .isPresent()) {
            root = "cleanops/proofs/" + req.assignmentId() + "/";
        } else {
            throw forbidden();
        }

        String ext = switch (req.contentType()) {
            case "image/jpeg" -> "jpg";
            case "image/png" -> "png";
            default -> "webp";
        };
        String path = root + UUID.randomUUID() + "." + ext;

        if (supabaseUrl == null || supabaseUrl.isBlank()) {
            String stub = "http://localhost/test-storage/" + path;
            return new UploadGrantResponse(stub, stub, path, ttl);
        }
        if (serviceKey == null || serviceKey.isBlank()) {
            throw err("STORAGE_UNAVAILABLE", HttpStatus.SERVICE_UNAVAILABLE, "Storage is not configured");
        }

        String base = supabaseUrl.replaceAll("/+$", "");
        try {
            Map<?, ?> response = http.post()
                    .uri(URI.create(base + "/storage/v1/object/upload/sign/" + bucket + "/" + path))
                    .header("apikey", serviceKey)
                    .header("Authorization", "Bearer " + serviceKey)
                    .contentType(MediaType.APPLICATION_JSON)
                    .body(Map.of("expiresIn", ttl))
                    .retrieve()
                    .body(Map.class);

            Object rawSigned = response == null ? null
                    : (response.get("url") != null ? response.get("url") : response.get("signedURL"));
            if (rawSigned == null || String.valueOf(rawSigned).isBlank()) {
                throw new IllegalStateException("Supabase upload sign response missing url");
            }

            // Supabase returns "/object/upload/sign/..." without "/storage/v1".
            String signed = String.valueOf(rawSigned).trim();
            if (signed.startsWith("/storage/v1/")) {
                signed = base + signed;
            } else if (signed.startsWith("/")) {
                signed = base + "/storage/v1" + signed;
            }

            return new UploadGrantResponse(
                    signed,
                    base + "/storage/v1/object/public/" + bucket + "/" + path,
                    path,
                    ttl);
        } catch (Exception e) {
            throw err("STORAGE_UNAVAILABLE", HttpStatus.BAD_GATEWAY, "Could not create upload grant");
        }
    }

    private static ApiException forbidden() {
        return err("FORBIDDEN", HttpStatus.FORBIDDEN, "Upload grant is not permitted");
    }

    private static ApiException err(String code, HttpStatus status, String message) {
        return new ApiException(code, status, message);
    }
}
