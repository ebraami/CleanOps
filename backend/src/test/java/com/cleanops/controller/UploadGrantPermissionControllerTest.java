package com.cleanops.controller;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.cleanops.dto.UploadGrantResponse;
import com.cleanops.service.StorageGrantService;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(StorageController.class)
@AutoConfigureMockMvc(addFilters = false)
class UploadGrantPermissionControllerTest {
    @Autowired
    MockMvc mvc;

    @MockBean
    StorageGrantService storage;

    @Test
    void authenticatedPrincipalPassedToStorageGrantService() throws Exception {
        UUID uid = UUID.randomUUID();
        SecurityContextHolder.getContext()
                .setAuthentication(new UsernamePasswordAuthenticationToken(uid, null, List.of()));
        when(storage.createGrant(eq(uid), any()))
                .thenReturn(new UploadGrantResponse("https://signed.test/x", "https://photo.test/x", "cleanops/reports/x", 120));

        mvc.perform(post("/api/v1/storage/upload-grant")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"purpose\":\"REPORT_BEFORE\",\"contentType\":\"image/jpeg\"}"))
                .andExpect(status().isOk());

        verify(storage).createGrant(eq(uid), any());
    }

    @AfterEach
    void clearSecurityContext() {
        SecurityContextHolder.clearContext();
    }
}
