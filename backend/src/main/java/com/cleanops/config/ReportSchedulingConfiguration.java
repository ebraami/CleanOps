package com.cleanops.config;

import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/** Enables the retry worker required by the report AI fallback workflow. */
@Configuration
@EnableScheduling
public class ReportSchedulingConfiguration {
}
