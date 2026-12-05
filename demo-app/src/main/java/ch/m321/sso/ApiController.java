package ch.m321.sso;

import java.util.Map;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class ApiController {

    @GetMapping("/api/data")
    Map<String, Object> data(@AuthenticationPrincipal Jwt jwt) {
        return Map.of(
                "message", "secret data",
                "sub", jwt.getSubject(),
                "issuer", jwt.getIssuer().toString(),
                "expires", jwt.getExpiresAt().toString());
    }
}
