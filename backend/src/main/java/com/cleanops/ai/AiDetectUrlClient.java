package com.cleanops.ai;

import com.cleanops.model.SeverityLevel;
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
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClientResponseException;

/** LLD 13 / ADR-005: 2s connect, 12s read, one retry on transient errors only. */
@Component
public class AiDetectUrlClient {
    private static final Logger log = LoggerFactory.getLogger(AiDetectUrlClient.class);
    private static final String INTERNAL_KEY_HEADER = "X-CleanOps-Internal-Key";
    private static final int MAX_ATTEMPTS = 2;
    private static final long BACKOFF_MILLIS = 500;

    private final RestClient client;
    private final String internalKey;

    public AiDetectUrlClient(String baseUrl) {
        this(baseUrl, "");
    }

    @Autowired
    public AiDetectUrlClient(
            @Value("${AI_SERVICE_URL:http://ai:8000}") String baseUrl,
            @Value("${CLEANOPS_AI_INTERNAL_KEY:}") String internalKey) {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(2_000);
        factory.setReadTimeout(12_000);
        this.client = RestClient.builder().baseUrl(baseUrl).requestFactory(factory).build();
        this.internalKey = (internalKey == null || internalKey.isBlank()) ? "" : internalKey.trim();
    }

    /** Empty means the analysis failed; the caller keeps the report waiting for AI. */
    public Optional<Severity> detect(String imageUrl) {
        for (int attempt = 1; attempt <= MAX_ATTEMPTS; attempt++) {
            try {
                RestClient.RequestBodySpec request = client.post()
                        .uri("/api/v1/detect-url")
                        .contentType(MediaType.APPLICATION_JSON);
                if (!internalKey.isEmpty()) {
                    request = request.header(INTERNAL_KEY_HEADER, internalKey);
                }
                DetectResponse response = request
                        .body(Map.of("image_url", imageUrl))
                        .retrieve()
                        .body(DetectResponse.class);
                return Optional.ofNullable(response)
                        .map(DetectResponse::severity)
                        .filter(s -> s.score() != null && s.level() != null);
            } catch (RestClientResponseException ex) {
                int status = ex.getStatusCode().value();
                log.warn("AI service returned HTTP {}", status);
                if (status != 502 && status != 503 && status != 504) {
                    break;
                }
            } catch (ResourceAccessException ex) {
                log.warn("AI service unreachable: {}", ex.getMessage());
            } catch (RestClientException ex) {
                log.warn("AI service response could not be read: {}", ex.getMessage());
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
    public record DetectResponse(Severity severity) {}

    @JsonIgnoreProperties(ignoreUnknown = true)
    public record Severity(BigDecimal score, SeverityLevel level,
            @JsonProperty("dominant_class") String dominantClass) {}
}
