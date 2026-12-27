package com.cleanops.service;

import java.util.List;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.MediaType;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;

@Component
@ConditionalOnProperty(name = "CLEANOPS_MAIL_PROVIDER", havingValue = "resend")
public class ResendOtpEmailSender implements OtpEmailSender {
    private final String apiKey;
    private final String from;
    private final RestClient http;

    public ResendOtpEmailSender(
            @Value("${CLEANOPS_RESEND_API_KEY:}") String apiKey,
            @Value("${CLEANOPS_RESEND_FROM:CleanOps <no-reply@cleanops.example.com>}") String from) {
        if (apiKey == null || apiKey.isBlank()) {
            throw new IllegalStateException("CLEANOPS_RESEND_API_KEY is required when CLEANOPS_MAIL_PROVIDER=resend");
        }
        this.apiKey = apiKey;
        this.from = from;
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(5_000);
        factory.setReadTimeout(10_000);
        this.http = RestClient.builder().requestFactory(factory).build();
    }

    @Override
    public void sendResetCode(String toEmail, String sixDigitCode) {
        http.post()
                .uri("https://api.resend.com/emails")
                .header("Authorization", "Bearer " + apiKey)
                .contentType(MediaType.APPLICATION_JSON)
                .body(Map.of(
                        "from", from,
                        "to", List.of(toEmail),
                        "subject", "Your CleanOps password reset code",
                        "text", "Your CleanOps password reset code is " + sixDigitCode
                                + ". It expires in 10 minutes."))
                .retrieve()
                .toBodilessEntity();
    }
}
