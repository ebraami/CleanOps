package com.cleanops.ai;

import static org.junit.jupiter.api.Assertions.*;

import com.cleanops.model.SeverityLevel;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;

class AiDetectUrlClientTest {
    private static final String OK = """
            {"severity":{"score":2.38,"level":"LOW","dominant_class":"Plastic"},"report_flags":[],"inference_ms":1.0}
            """;

    private final AtomicInteger calls = new AtomicInteger();
    private HttpServer server;

    @AfterEach void stop() {
        server.stop(0);
    }

    @Test void readsSeverityFromResponse() throws IOException {
        var result = client(200).detect("https://example.com/a.jpg").orElseThrow();

        assertEquals(SeverityLevel.LOW, result.level());
        assertEquals("Plastic", result.dominantClass());
        assertEquals(1, calls.get());
    }

    @Test void treatsNoWasteResponseAsSuccessfulSeverity() throws IOException {
        var result = client(200, """
                {"severity":{"score":0.0,"level":"LOW","dominant_class":null}}
                """).detect("https://example.com/a.jpg").orElseThrow();

        assertEquals(SeverityLevel.LOW, result.level());
        assertEquals(0, result.score().compareTo(java.math.BigDecimal.ZERO));
        assertNull(result.dominantClass());
        assertEquals(1, calls.get());
    }

    @Test void retriesOnceOnTransientError() throws IOException {
        assertTrue(client(503).detect("https://example.com/a.jpg").isEmpty());
        assertEquals(2, calls.get());
    }

    @Test void doesNotRetryBadRequest() throws IOException {
        assertTrue(client(400).detect("https://example.com/a.jpg").isEmpty());
        assertEquals(1, calls.get());
    }

    private AiDetectUrlClient client(int status) throws IOException {
        return client(status, status == 200 ? OK : "{\"detail\":\"error\"}");
    }

    private AiDetectUrlClient client(int status, String responseBody) throws IOException {
        server = HttpServer.create(new InetSocketAddress("localhost", 0), 0);
        server.createContext("/api/v1/detect-url", exchange -> {
            calls.incrementAndGet();
            exchange.getRequestBody().readAllBytes();
            byte[] body = responseBody.getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().set("Content-Type", "application/json");
            exchange.sendResponseHeaders(status, body.length);
            exchange.getResponseBody().write(body);
            exchange.close();
        });
        server.start();
        return new AiDetectUrlClient("http://localhost:" + server.getAddress().getPort());
    }
}
