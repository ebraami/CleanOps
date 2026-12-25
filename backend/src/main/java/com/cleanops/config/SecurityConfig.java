
package com.cleanops.config;

import com.cleanops.repository.UserRepository;
import com.cleanops.exception.ProblemDetailWriter;
import com.cleanops.security.AuthRateLimitFilter;
import com.cleanops.security.AuthRateLimitService;
import com.cleanops.security.JwtAuthenticationFilter;
import com.cleanops.security.JwtService;
import com.fasterxml.jackson.databind.ObjectMapper;
import java.util.ArrayList;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.annotation.Order;
import org.springframework.http.HttpMethod;
import org.springframework.http.HttpStatus;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

@Configuration
public class SecurityConfig {
    @Bean
    PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder(12);
    }

    @Bean
    CorsConfigurationSource corsConfigurationSource(
            @Value("${CLEANOPS_ADMIN_WEB_ORIGIN:}") String adminWebOrigin) {
        var config = new CorsConfiguration();
        var patterns = new ArrayList<String>();
        patterns.add("http://localhost:*");
        patterns.add("http://127.0.0.1:*");
        if (adminWebOrigin != null && !adminWebOrigin.isBlank()) {
            for (String origin : adminWebOrigin.split(",")) {
                String trimmed = origin.trim();
                if (!trimmed.isEmpty()) {
                    patterns.add(trimmed);
                }
            }
        }
        config.setAllowedOriginPatterns(patterns);
        config.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        config.setAllowedHeaders(List.of("Authorization", "Content-Type", "Accept"));
        config.setAllowCredentials(false);
        config.setMaxAge(3600L);

        var source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/api/v1/**", config);
        source.registerCorsConfiguration("/health", config);
        return source;
    }

    @Bean
    AuthRateLimitService authRateLimitService(
            @Value("${cleanops.security.rate-limiting.enabled:true}") boolean enabled) {
        return new AuthRateLimitService(enabled);
    }

    @Bean
    @Order(1)
    SecurityFilterChain apiSecurityFilterChain(
            HttpSecurity http,
            JwtService jwtService,
            UserRepository users,
            AuthRateLimitService rateLimiter,
            ObjectMapper mapper) throws Exception {

        var rateLimitFilter = new AuthRateLimitFilter(rateLimiter, mapper);
        var filter = new JwtAuthenticationFilter(jwtService, users, mapper);

        http.securityMatcher("/api/v1/**", "/health")
                .csrf(csrf -> csrf.disable())
                .cors(Customizer.withDefaults())
                .sessionManagement(s ->
                        s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .exceptionHandling(e -> e
                        .authenticationEntryPoint((req, res, ex) ->
                                ProblemDetailWriter.write(req, res, mapper,
                                        HttpStatus.UNAUTHORIZED, "UNAUTHORIZED",
                                        "Authentication required"))
                        .accessDeniedHandler((req, res, ex) ->
                                ProblemDetailWriter.write(req, res, mapper,
                                        HttpStatus.FORBIDDEN, "FORBIDDEN",
                                        "Access denied")))
                .authorizeHttpRequests(a -> a
                        .requestMatchers(HttpMethod.POST,
                                "/api/v1/auth/register/citizen",
                                "/api/v1/auth/register/staff",
                                "/api/v1/auth/register/company-application",
                                "/api/v1/auth/login",
                                "/api/v1/auth/google",
                                "/api/v1/auth/forgot-password",
                                "/api/v1/auth/reset-password/verify-code",
                                "/api/v1/auth/reset-password",
                                "/api/v1/applications/company").permitAll()
                        .requestMatchers(HttpMethod.GET,
                                "/api/v1/auth/invite-code/validate").permitAll()
                        .requestMatchers(HttpMethod.GET, "/api/v1/applications/me")
                        .hasAnyAuthority("STATUS_ACTIVE", "STATUS_PENDING_APPROVAL")
                        .requestMatchers(HttpMethod.POST, "/api/v1/applications/me/withdraw")
                        .hasAnyAuthority("STATUS_ACTIVE", "STATUS_PENDING_APPROVAL")
                        .requestMatchers(HttpMethod.GET, "/api/v1/users/me")
                        .hasAnyAuthority("STATUS_ACTIVE", "STATUS_PENDING_APPROVAL")
                        .requestMatchers(HttpMethod.PATCH, "/api/v1/users/me")
                        .hasAnyAuthority("STATUS_ACTIVE", "STATUS_PENDING_APPROVAL")
                        .requestMatchers(HttpMethod.GET, "/health").permitAll()
                        .anyRequest().hasAuthority("STATUS_ACTIVE"))
                .addFilterBefore(filter, UsernamePasswordAuthenticationFilter.class)
                .addFilterBefore(rateLimitFilter, JwtAuthenticationFilter.class);

        return http.build();
    }

    @Bean
    @Order(2)
    SecurityFilterChain otherRoutesSecurityFilterChain(HttpSecurity http) throws Exception {
        http.csrf(csrf -> csrf.disable())
                .authorizeHttpRequests(a -> a.anyRequest().permitAll());
        return http.build();
    }
}
