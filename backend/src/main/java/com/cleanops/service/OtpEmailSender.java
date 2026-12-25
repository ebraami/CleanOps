package com.cleanops.service;

public interface OtpEmailSender {
    void sendResetCode(String toEmail, String sixDigitCode);
}
