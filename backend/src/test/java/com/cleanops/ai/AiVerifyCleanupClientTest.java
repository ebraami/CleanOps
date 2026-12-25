package com.cleanops.ai;

import static org.junit.jupiter.api.Assertions.*;

import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicInteger;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

class AiVerifyCleanupClientTest {
    private static final String OK = """
            {"cleared":true,"before_count":4,"after_count":0,"after_severity_score":0.0,
             "duplicate_suspect":false,"blur_warning":false,"audit_summary":"Cleared"}
            """;

    private final AtomicInteger calls = new AtomicInteger();
    private final AtomicReference<String> receivedKey = new AtomicReference<>();
    private HttpServer server;

    @AfterEach void stop() {
        server.stop(0);
    }

    @Test void readsVerdictAndSendsKey() throws IOException {
        var verdict = client(200, "secret").verify("https://x/b.jpg", "https://x/a.jpg").orElseThrow();

        assertTrue(verdict.cleared());
        assertFalse(verdict.duplicateSuspect());
        assertEquals("Cleared", verdict.auditSummary());
        assertEquals("secret", receivedKey.get());
    }

    @Test void omitsBlankKey() throws IOException {
        assertTrue(client(200, "  ").verify("https://x/b.jpg", "https://x/a.jpg").isPresent());
        assertNull(receivedKey.get());
    }

    @Test void returnsEmptyAfterOneRetryOn503() throws IOException {
        assertTrue(client(503, "").verify("https://x/b.jpg", "https://x/a.jpg").isEmpty());
        assertEquals(2, calls.get());
    }

    private AiVerifyCleanupClient client(int status, String key) throws IOException {
        server = HttpServer.create(new InetSocketAddress("localhost", 0), 0);
        server.createContext("/api/v1/verify-cleanup", exchange -> {
            calls.incrementAndGet();
            receivedKey.set(exchange.getRequestHeaders().getFirst("X-CleanOps-Internal-Key"));
            exchange.getRequestBody().readAllBytes();
            byte[] body = (status == 200 ? OK : "{}").getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().set("Content-Type", "application/json");
            exchange.sendResponseHeaders(status, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        server.start();
        return new AiVerifyCleanupClient("http://localhost:" + server.getAddress().getPort(), key);
    }
}