package com.cleanops.ai;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import java.math.BigDecimal;
import java.util.Map;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.ResourceAccessException;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientResponseException;

/** Optional after-proof audit: fails open so AI downtime never blocks a proof. */
@Component
public class AiVerifyCleanupClient {
    private static final Logger log = LoggerFactory.getLogger(AiVerifyCleanupClient.class);
    private static final String INTERNAL_KEY_HEADER = "X-CleanOps-Internal-Key";
    private static final int MAX_ATTEMPTS = 2;
    private static final long BACKOFF_MILLIS = 500;

    private final RestClient client;
    private final String internalKey;

    public AiVerifyCleanupClient(String baseUrl) {
        this(baseUrl, "");
    }

    @Autowired
    public AiVerifyCleanupClient(
            @Value("${AI_SERVICE_URL:http://ai:8000}") String baseUrl,
            @Value("${CLEANOPS_AI_INTERNAL_KEY:}") String internalKey) {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(2_000);
        factory.setReadTimeout(12_000);
        this.client = RestClient.builder().baseUrl(baseUrl).requestFactory(factory).build();
        this.internalKey = (internalKey == null || internalKey.isBlank()) ? "" : internalKey.trim();
    }

    public Optional<Verdict> verify(String beforeUrl, String afterUrl) {
        if (beforeUrl == null || afterUrl == null) {
            return Optional.empty();
        }
        for (int attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
            try {
                RestClient.RequestBodySpec request = client.post()
                        .uri("/api/v1/verify-cleanup")
                        .contentType(MediaType.APPLICATION_JSON);
                if (!internalKey.isEmpty()) {
                    request = request.header(INTERNAL_KEY_HEADER, internalKey);
                }
                Verdict verdict = request
                        .body(Map.of("before_url", beforeUrl, "after_url", afterUrl))
                        .retrieve()
                        .body(Verdict.class);
                return Optional.ofNullable(verdict).filter(v -> v.cleared() != null);
            } catch (RestClientResponseException ex) {
                int status = ex.getStatusCode().value();
                log.warn("AI cleanup audit returned HTTP {}", status);
                if (status != 502 && status != 503 && status != 504) {
                    break;
                }
            } catch (ResourceAccessException ex) {
                log.warn("AI cleanup audit unreachable: {}", ex.getMessage());
            } catch (RuntimeException ex) {
                log.warn("AI cleanup audit failed: {}", ex.getMessage());
                break;
            }
            if (attempt < MAX_ATTEMPTS && !pause()) {
                break;
            }
        }
        return Optional.empty();
    }

    private static boolean pause() {
        try {
            Thread.sleep(BACKOFF_MILLIS);
            return true;
        } catch (InterruptedException ex) {
            Thread.currentThread().interrupt();
            return false;
        }
    }

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record Verdict(
            Boolean cleared,
            @JsonProperty("duplicate_suspect") Boolean duplicateSuspect,
            @JsonProperty("after_severity_score") BigDecimal afterScore,
            @JsonProperty("audit_summary") String auditSummary,
            @JsonProperty("blur_warning") Boolean blurWarning) {}
}