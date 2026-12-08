package eu.faircode.email;

import static org.junit.Assert.assertSame;
import static org.junit.Assert.assertTrue;

import net.openid.appauth.ClientSecretPost;
import net.openid.appauth.NoClientAuthentication;

import org.junit.Test;

public class OAuthClientAuthenticationTest {
    @Test
    public void usesSecretForMatchingClient() {
        EmailProvider.OAuth profile = new EmailProvider.OAuth();
        profile.clientId = "fixture-client";
        profile.clientSecret = "fixture-only";

        assertTrue(profile.clientAuthentication("fixture-client") instanceof ClientSecretPost);
    }

    @Test
    public void doesNotUseProfileSecretForCustomClient() {
        EmailProvider.OAuth profile = new EmailProvider.OAuth();
        profile.clientId = "fixture-client";
        profile.clientSecret = "fixture-only";

        assertSame(NoClientAuthentication.INSTANCE, profile.clientAuthentication("custom-client"));
    }

    @Test
    public void publicClientUsesNoClientAuthentication() {
        EmailProvider.OAuth profile = new EmailProvider.OAuth();
        profile.clientId = "fixture-client";

        assertSame(NoClientAuthentication.INSTANCE, profile.clientAuthentication("fixture-client"));
    }
}
