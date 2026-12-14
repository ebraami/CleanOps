package com.cleanops;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.cleanops.repository.UserRepository;
import com.cleanops.security.GoogleTokenVerifier;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.mockito.Mockito;
import com.jayway.jsonpath.JsonPath;

@SpringBootTest
@AutoConfigureMockMvc
class AuthControllerTest {

    @Autowired MockMvc mvc;
    @Autowired UserRepository users;
    @MockBean GoogleTokenVerifier google;

    private ResultActions post_(String path, String json) throws Exception {
        return mvc.perform(post("/api/v1/auth/" + path)
                .contentType(MediaType.APPLICATION_JSON).content(json));
    }

    private static String credentials(String email, String password) {
        return "{\"email\":\"" + email + "\",\"password\":\"" + password + "\"}";
    }

    private ResultActions register(String email) throws Exception {
        return post_("register/citizen", "{\"fullName\":\"Test User\",\"email\":\""
                + email + "\",\"password\":\"Password123\"}");
    }

    @Test
    void register201_thenDuplicate409() throws Exception {
        register("a@test.com").andExpect(status().isCreated())
                .andExpect(jsonPath("$.tokenType").value("Bearer"))
                .andExpect(jsonPath("$.user.role").value("CITIZEN"));
        register("a@test.com").andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("DUPLICATE_EMAIL"));
    }

    @Test
    void invalidBody400() throws Exception {
        post_("register/citizen", "{}").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.fieldErrors.email").exists());
    }

    @Test
    void profileGetPatchDelete() throws Exception {
        String body = register("b@test.com").andReturn().getResponse().getContentAsString();
        String bearer = "Bearer " + JsonPath.read(body, "$.accessToken");

        mvc.perform(get("/api/v1/users/me").header("Authorization", bearer))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.email").value("b@test.com"));
        mvc.perform(patch("/api/v1/users/me").header("Authorization", bearer)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"fullName\":\"New Name\"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.fullName").value("New Name"));
        mvc.perform(delete("/api/v1/users/me").header("Authorization", bearer))
                .andExpect(status().isNoContent());
    }

    @Test
    void noToken401() throws Exception {
        mvc.perform(get("/api/v1/users/me")).andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("UNAUTHORIZED"));
    }

    @Test
    void suspended403() throws Exception {
        register("c@test.com");
        var user = users.findByEmail("c@test.com").orElseThrow();
        user.setAccountStatus("SUSPENDED");
        users.save(user);
        post_("login", credentials("c@test.com", "Password123"))
                .andExpect(status().isForbidden());
    }

    @Test
    void lockedAfterFiveFailures429() throws Exception {
        register("d@test.com");
        for (int i = 0; i < 5; i++) {
            post_("login", credentials("d@test.com", "WrongPass123"))
                    .andExpect(status().isUnauthorized());
        }
        post_("login", credentials("d@test.com", "Password123"))
                .andExpect(status().isTooManyRequests());
    }

    @Test
    void googleNewUser201_thenExisting200() throws Exception {
        Mockito.when(google.verify(Mockito.anyString()))
                .thenReturn(new GoogleTokenVerifier.GoogleUser("sub-1", "g@test.com", "Google User"));
        String json = "{\"idToken\":\"fake-google-id-token-123456\"}";
        post_("google", json).andExpect(status().isCreated());
        post_("google", json).andExpect(status().isOk());
    }
}