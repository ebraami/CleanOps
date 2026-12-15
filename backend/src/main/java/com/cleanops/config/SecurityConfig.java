
package com.cleanops.config;

import com.cleanops.repository.UserRepository;
import com.cleanops.exception.ProblemDetailWriter;
import com.cleanops.security.JwtAuthenticationFilter;
import com.cleanops.security.JwtService;
import com.fasterxml.jackson.databind.ObjectMapper;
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

@Configuration
public class SecurityConfig {
    @Bean
    PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder(12);
    }

    @Bean
    @Order(1)
    SecurityFilterChain apiSecurityFilterChain(
            HttpSecurity http,
            JwtService jwtService,
            UserRepository users,
            ObjectMapper mapper) throws Exception {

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
                                "/api/v1/applications/company").permitAll()
                        .requestMatchers(HttpMethod.GET,
                                "/api/v1/auth/invite-code/validate").permitAll()
                        .requestMatchers(HttpMethod.GET, "/api/v1/applications/me")
                        .hasAnyAuthority("STATUS_ACTIVE", "STATUS_PENDING_APPROVAL")
                        .requestMatchers(HttpMethod.POST, "/api/v1/applications/me/withdraw")
                        .hasAnyAuthority("STATUS_ACTIVE", "STATUS_PENDING_APPROVAL")
                        .requestMatchers(HttpMethod.GET, "/health").permitAll()
                        .anyRequest().hasAuthority("STATUS_ACTIVE"))
                .addFilterBefore(filter, UsernamePasswordAuthenticationFilter.class);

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
