package com.cleanops.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.cleanops.exception.ApiException;
import com.cleanops.service.ReportService;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(ReportController.class)
@AutoConfigureMockMvc(addFilters = false)
class ReportStateGuardControllerTest {
    @Autowired
    MockMvc mvc;

    @MockBean
    ReportService reports;

    @Test
    void patchDelegatesReportIdOwnerAndPayload() throws Exception {
        UUID userId = UUID.randomUUID();
        UUID reportId = UUID.randomUUID();
        setAuthenticatedUser(userId);
        when(reports.update(eq(userId), eq(reportId), any()))
                .thenThrow(new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, "Report is no longer editable"));

        mvc.perform(patch("/api/v1/reports/" + reportId)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"description\":\"update\"}"))
                .andExpect(status().isConflict());

        verify(reports).update(eq(userId), eq(reportId), any());
    }

    @Test
    void deleteDelegatesToCancellationService() throws Exception {
        UUID userId = UUID.randomUUID();
        UUID reportId = UUID.randomUUID();
        setAuthenticatedUser(userId);
        when(reports.cancel(userId, reportId))
                .thenThrow(new ApiException("STATE_CONFLICT", HttpStatus.CONFLICT, "Report is no longer editable"));

        mvc.perform(delete("/api/v1/reports/" + reportId))
                .andExpect(status().isConflict());

        verify(reports).cancel(userId, reportId);
    }

    private void setAuthenticatedUser(UUID userId) {
        SecurityContextHolder.getContext()
                .setAuthentication(new UsernamePasswordAuthenticationToken(userId, null, List.of()));
    }

    @AfterEach
    void clearSecurityContext() {
        SecurityContextHolder.clearContext();
    }
}
