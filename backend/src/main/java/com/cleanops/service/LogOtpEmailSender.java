package com.cleanops.service;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.stereotype.Component;

@Component
@ConditionalOnProperty(name = "CLEANOPS_MAIL_PROVIDER", havingValue = "log", matchIfMissing = true)
public class LogOtpEmailSender implements OtpEmailSender {
    private static final Logger log = LoggerFactory.getLogger(LogOtpEmailSender.class);

    @Override
    public void sendResetCode(String toEmail, String sixDigitCode) {
        log.info("Password reset OTP for {}: {} (log mail provider)", mask(toEmail), sixDigitCode);
    }

    private static String mask(String email) {
        int at = email.indexOf('@');
        if (at <= 1) return "***" + (at >= 0 ? email.substring(at) : "");
        return email.charAt(0) + "***" + email.substring(at);
    }
}
