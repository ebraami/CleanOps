package com.cleanops.controller;

import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;
import com.cleanops.dto.*;
import com.cleanops.service.*;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.http.HttpStatus;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.test.web.servlet.MockMvc;
import org.junit.jupiter.api.AfterEach;
import org.springframework.test.web.servlet.MvcResult;
import com.cleanops.exception.ApiException;

@WebMvcTest(controllers={ReportController.class,StorageController.class})
@AutoConfigureMockMvc(addFilters = false)
@Import(com.cleanops.exception.GlobalExceptionHandler.class)
class Be2aControllerTest {
 @Autowired MockMvc mvc;
 @MockBean ReportService reports;
 @MockBean StorageGrantService storage;
 @Test void rejectsInvalidCoordinatesBeforeServiceCall() throws Exception {
  authenticate();
  mvc.perform(post("/api/v1/reports").contentType(MediaType.APPLICATION_JSON).content("{\"latitude\":91,\"longitude\":0,\"photoUrl\":\"https://supabase.test/storage/v1/object/public/cleanops-media/a.jpg\"}"))
   .andExpect(status().isBadRequest()); verifyNoInteractions(reports);
 }
 @Test void rejectsInvalidUploadMimeType() throws Exception {
  authenticate();
  mvc.perform(post("/api/v1/storage/upload-grant").contentType(MediaType.APPLICATION_JSON).content("{\"purpose\":\"REPORT_BEFORE\",\"contentType\":\"text/plain\"}"))
   .andExpect(status().isBadRequest()); verifyNoInteractions(storage);
 }
 @Test void returns201ForAnalyzedAndPendingAiReportResponses() throws Exception {
  authenticate();
  UUID id=UUID.randomUUID();
  when(reports.create(any(UUID.class),any())).thenReturn(response(id,"ANALYZED"),response(id,"PENDING_AI"));
  String body="{\"latitude\":30,\"longitude\":31,\"photoUrl\":\"https://cleanops.supabase.co/storage/v1/object/public/cleanops-media/x.jpg\"}";
  mvc.perform(post("/api/v1/reports").contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isCreated());
  mvc.perform(post("/api/v1/reports").contentType(MediaType.APPLICATION_JSON).content(body)).andExpect(status().isCreated());
 }
 @Test void returns422ForUnservedReportCoordinates() throws Exception {
  authenticate();
  when(reports.create(any(UUID.class),any())).thenThrow(new ApiException("AREA_NOT_SERVED",HttpStatus.UNPROCESSABLE_ENTITY,"area / region not served yet"));
  mvc.perform(post("/api/v1/reports").contentType(MediaType.APPLICATION_JSON).content("{\"latitude\":30,\"longitude\":31,\"photoUrl\":\"https://cleanops.supabase.co/storage/v1/object/public/cleanops-media/x.jpg\"}"))
    .andExpect(status().isUnprocessableEntity());
 }
 private ReportResponse response(UUID id,String state){return new ReportResponse(id,state,null,null,null,null,"https://cleanops.supabase.co/storage/v1/object/public/cleanops-media/x.jpg",null,new ReportResponse.LocationView(UUID.randomUUID(),"Downtown",30,31,"Cairo","Z1"),java.util.List.of(),java.time.Instant.now(),null);}
 private void authenticate(){SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken(UUID.randomUUID(),null,java.util.List.of()));}
 @AfterEach void clearAuthentication(){SecurityContextHolder.clearContext();}
}
