package ch.m321.sso;

import java.nio.charset.StandardCharsets;
import java.util.Base64;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.annotation.RegisteredOAuth2AuthorizedClient;
import org.springframework.security.oauth2.core.oidc.user.OidcUser;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
public class WebController {

    private final String appName;

    WebController(@Value("${app.name}") String appName) {
        this.appName = appName;
    }

    @GetMapping(value = "/", produces = MediaType.TEXT_HTML_VALUE)
    String home() {
        return page("""
                <h1>%s</h1>
                <ul>
                  <li><a href="/public">/public</a> - open to everyone</li>
                  <li><a href="/protected">/protected</a> - needs login (ID token)</li>
                  <li><a href="/tokens">/tokens</a> - ID token vs. access token</li>
                  <li>/api/data - REST API, needs an access token in the Authorization header</li>
                </ul>
                <form method="post" action="/logout"><button>Logout</button></form>
                """.formatted(appName));
    }

    @GetMapping(value = "/public", produces = MediaType.TEXT_PLAIN_VALUE)
    String publicPage() {
        return "[" + appName + "] public page - no login required";
    }

    @GetMapping(value = "/protected", produces = MediaType.TEXT_PLAIN_VALUE)
    String protectedPage(@AuthenticationPrincipal OidcUser user) {
        return "[" + appName + "] protected page\n"
                + "Hello " + user.getFullName() + " (" + user.getEmail() + ")\n"
                + "sub=" + user.getSubject() + "\n"
                + "iss=" + user.getIssuer() + "\n"
                + "aud=" + user.getAudience();
    }

    @GetMapping(value = "/tokens", produces = MediaType.TEXT_PLAIN_VALUE)
    String tokens(@AuthenticationPrincipal OidcUser user,
                  @RegisteredOAuth2AuthorizedClient("zitadel") OAuth2AuthorizedClient client) {
        String idToken = user.getIdToken().getTokenValue();
        String accessToken = client.getAccessToken().getTokenValue();
        return "=== ID TOKEN (for the client app: who logged in?) ===\n" + decode(idToken)
                + "\n\n=== ACCESS TOKEN (for the API: what may the bearer do?) ===\n" + decode(accessToken)
                + "\n\nUse it against the API:\ncurl -H 'Authorization: Bearer " + accessToken
                + "' http://localhost:8081/api/data\n";
    }

    private static String decode(String jwt) {
        String[] parts = jwt.split("\\.");
        if (parts.length < 2) {
            return "(opaque token, not a JWT)";
        }
        return new String(Base64.getUrlDecoder().decode(parts[1]), StandardCharsets.UTF_8);
    }

    private String page(String body) {
        return "<!doctype html><meta charset=utf-8><title>" + appName + "</title>"
                + "<body style='font-family:sans-serif;margin:2em'>" + body + "</body>";
    }
}
