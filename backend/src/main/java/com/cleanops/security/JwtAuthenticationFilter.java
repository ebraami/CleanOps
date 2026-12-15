
package com.cleanops.security;

import com.cleanops.exception.ProblemDetailWriter;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.User;
import com.cleanops.repository.UserRepository;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.jsonwebtoken.Claims;
import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.filter.OncePerRequestFilter;

public class JwtAuthenticationFilter extends OncePerRequestFilter {

    private final JwtService jwtService;
    private final UserRepository users;
    private final ObjectMapper objectMapper;

    public JwtAuthenticationFilter(
            JwtService jwtService, UserRepository users, ObjectMapper objectMapper) {
        this.jwtService = jwtService;
        this.users = users;
        this.objectMapper = objectMapper;
    }

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain chain) throws ServletException, IOException {

        String header = request.getHeader("Authorization");

        if (header == null) {
            chain.doFilter(request, response);
            return;
        }

        if (!header.startsWith("Bearer ") || header.substring(7).isBlank()) {
            reject(request, response);
            return;
        }

        final UUID userId;

        try {
            Claims claims = jwtService.parse(header.substring(7).trim());
            userId = UUID.fromString(claims.getSubject());
        } catch (RuntimeException ex) {
            reject(request, response);
            return;
        }

        User user = users.findById(userId).orElse(null);

        if (user == null) {
            reject(request, response);
            return;
        }

        AccountStatus status = user.getAccountStatus();

        if (status != AccountStatus.ACTIVE
                && status != AccountStatus.PENDING_APPROVAL) {
            reject(request, response);
            return;
        }

        var authorities = List.of(
                new SimpleGrantedAuthority("ROLE_" + user.getRole().name()),
                new SimpleGrantedAuthority("STATUS_" + status.name())
        );

        var authentication =
                new UsernamePasswordAuthenticationToken(userId, null, authorities);

        SecurityContextHolder.getContext().setAuthentication(authentication);
        chain.doFilter(request, response);
    }

    private void reject(
            HttpServletRequest request, HttpServletResponse response) throws IOException {
        SecurityContextHolder.clearContext();
        ProblemDetailWriter.write(
                request, response, objectMapper,
                HttpStatus.UNAUTHORIZED, "UNAUTHORIZED",
                "Missing, invalid, or expired bearer token");
    }
}
