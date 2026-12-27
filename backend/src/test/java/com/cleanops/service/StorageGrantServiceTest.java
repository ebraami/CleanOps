package com.cleanops.service;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

import com.cleanops.dto.UploadGrantRequest;
import com.cleanops.dto.UploadGrantResponse;
import com.cleanops.exception.ApiException;
import com.cleanops.model.AccountStatus;
import com.cleanops.model.Assignment;
import com.cleanops.model.AssignmentStatus;
import com.cleanops.model.Role;
import com.cleanops.model.User;
import com.cleanops.repository.AssignmentRepository;
import com.cleanops.repository.UserRepository;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.test.web.client.response.MockRestResponseCreators;
import org.springframework.web.client.RestClient;

class StorageGrantServiceTest {
    @Test
    void citizenBeforeImageGetsScopedGrant() {
        UserRepository users = mock(UserRepository.class);
        AssignmentRepository assignments = mock(AssignmentRepository.class);
        UUID id = UUID.randomUUID();
        User citizen = new User();
        citizen.setId(id);
        citizen.setRole(Role.CITIZEN);
        citizen.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(id)).thenReturn(Optional.of(citizen));

        StorageGrantService service = new StorageGrantService(users, assignments);
        ReflectionTestUtils.setField(service, "supabaseUrl", "");

        UploadGrantResponse response = service.createGrant(
                id, new UploadGrantRequest("REPORT_BEFORE", null, "image/jpeg"));

        assertTrue(response.objectPath().startsWith("cleanops/reports/" + id + "/"));
        assertTrue(response.objectPath().endsWith(".jpg"));
    }

    @Test
    void citizenCannotGetAssignmentProofGrant() {
        UserRepository users = mock(UserRepository.class);
        UUID id = UUID.randomUUID();
        User citizen = new User();
        citizen.setId(id);
        citizen.setRole(Role.CITIZEN);
        citizen.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(id)).thenReturn(Optional.of(citizen));

        StorageGrantService service = new StorageGrantService(users, mock(AssignmentRepository.class));

        ApiException ex = assertThrows(ApiException.class,
                () -> service.createGrant(id, new UploadGrantRequest("ASSIGNMENT_AFTER", UUID.randomUUID(), "image/png")));
        assertEquals(HttpStatus.FORBIDDEN, ex.getStatus());
    }

    @Test
    void activeAssignedTeamMemberGetsApiKeyAndBearerAuthenticatedSupabaseGrant() {
        UserRepository users = mock(UserRepository.class);
        AssignmentRepository assignments = mock(AssignmentRepository.class);
        UUID uid = UUID.randomUUID();
        UUID aid = UUID.randomUUID();
        User member = new User();
        member.setId(uid);
        member.setRole(Role.TEAM_MEMBER);
        member.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(uid)).thenReturn(Optional.of(member));
        Assignment assignment = new Assignment();
        assignment.setStatus(AssignmentStatus.IN_PROGRESS);
        com.cleanops.model.CleaningTeam team = new com.cleanops.model.CleaningTeam();
        team.setActive(true);
        assignment.setTeam(team);
        when(assignments.findActiveAssignmentForMember(aid, uid, AssignmentStatus.CANCELLED))
                .thenReturn(Optional.of(assignment));

        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        server.expect(request -> {
            assertEquals("POST", request.getMethod().name());
            assertEquals("service-secret", request.getHeaders().getFirst("apikey"));
            assertEquals("Bearer service-secret", request.getHeaders().getFirst("Authorization"));
        }).andRespond(MockRestResponseCreators.withSuccess(
                "{\"url\":\"/object/upload/sign/cleanops-media/path?token=abc\",\"token\":\"abc\"}",
                MediaType.APPLICATION_JSON));

        StorageGrantService service = new StorageGrantService(users, assignments, builder.build());
        ReflectionTestUtils.setField(service, "supabaseUrl", "https://cleanops.supabase.co");
        ReflectionTestUtils.setField(service, "serviceKey", "service-secret");

        UploadGrantResponse response = service.createGrant(
                uid, new UploadGrantRequest("ASSIGNMENT_AFTER", aid, "image/png"));

        assertTrue(response.objectPath().startsWith("cleanops/proofs/" + aid + "/"));
        assertEquals(
                "https://cleanops.supabase.co/storage/v1/object/upload/sign/cleanops-media/path?token=abc",
                response.signedUploadUrl());
        assertEquals(
                "https://cleanops.supabase.co/storage/v1/object/public/cleanops-media/" + response.objectPath(),
                response.publicPhotoUrl());
        server.verify();
        verify(assignments).findActiveAssignmentForMember(aid, uid, AssignmentStatus.CANCELLED);
    }

    @Test
    void doesNotDoublePrefixWhenSignedUrlAlreadyIncludesStorageV1() {
        UserRepository users = mock(UserRepository.class);
        AssignmentRepository assignments = mock(AssignmentRepository.class);
        UUID uid = UUID.randomUUID();
        User citizen = new User();
        citizen.setId(uid);
        citizen.setRole(Role.CITIZEN);
        citizen.setAccountStatus(AccountStatus.ACTIVE);
        when(users.findById(uid)).thenReturn(Optional.of(citizen));

        RestClient.Builder builder = RestClient.builder();
        MockRestServiceServer server = MockRestServiceServer.bindTo(builder).build();
        server.expect(request -> assertEquals("POST", request.getMethod().name()))
                .andRespond(MockRestResponseCreators.withSuccess(
                        "{\"signedURL\":\"/storage/v1/object/upload/sign/cleanops-media/path?token=xyz\"}",
                        MediaType.APPLICATION_JSON));

        StorageGrantService service = new StorageGrantService(users, assignments, builder.build());
        ReflectionTestUtils.setField(service, "supabaseUrl", "https://cleanops.supabase.co");
        ReflectionTestUtils.setField(service, "serviceKey", "service-secret");

        UploadGrantResponse response = service.createGrant(
                uid, new UploadGrantRequest("REPORT_BEFORE", null, "image/webp"));

        assertEquals(
                "https://cleanops.supabase.co/storage/v1/object/upload/sign/cleanops-media/path?token=xyz",
                response.signedUploadUrl());
        server.verify();
    }

    @Test
    void rejectsInactiveTeamMemberAndInvalidAssignment() {
        UserRepository users = mock(UserRepository.class);
        AssignmentRepository assignments = mock(AssignmentRepository.class);
        UUID uid = UUID.randomUUID();
        UUID aid = UUID.randomUUID();
        User member = new User();
        member.setId(uid);
        member.setRole(Role.TEAM_MEMBER);
        member.setAccountStatus(AccountStatus.PENDING_APPROVAL);
        when(users.findById(uid)).thenReturn(Optional.of(member));

        StorageGrantService service = new StorageGrantService(users, assignments);
        ApiException inactive = assertThrows(ApiException.class,
                () -> service.createGrant(uid, new UploadGrantRequest("ASSIGNMENT_AFTER", aid, "image/jpeg")));
        assertEquals(HttpStatus.FORBIDDEN, inactive.getStatus());
        verifyNoInteractions(assignments);

        member.setAccountStatus(AccountStatus.ACTIVE);
        when(assignments.findActiveAssignmentForMember(aid, uid, AssignmentStatus.CANCELLED))
                .thenReturn(Optional.empty());
        ApiException unassigned = assertThrows(ApiException.class,
                () -> service.createGrant(uid, new UploadGrantRequest("ASSIGNMENT_AFTER", aid, "image/jpeg")));
        assertEquals(HttpStatus.FORBIDDEN, unassigned.getStatus());
    }
}
