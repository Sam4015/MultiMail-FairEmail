package eu.faircode.email;

import static org.junit.Assert.assertEquals;
import static org.junit.Assert.assertNotNull;

import java.nio.file.Path;

import javax.xml.parsers.DocumentBuilderFactory;

import org.junit.BeforeClass;
import org.junit.Test;
import org.w3c.dom.Element;
import org.w3c.dom.NodeList;

public class ProviderConfigurationTest {
    private static NodeList providers;

    @BeforeClass
    public static void loadProviderProfiles() throws Exception {
        providers = DocumentBuilderFactory.newInstance()
                .newDocumentBuilder()
                .parse(Path.of("src/main/res/xml/providers.xml").toFile())
                .getElementsByTagName("provider");
    }

    @Test
    public void gmailUsesTlsAndGoogleOAuth() {
        Element profile = profile("id", "gmail");
        assertServer(profile, "imap", "imap.gmail.com", "993", "false");
        assertServer(profile, "smtp", "smtp.gmail.com", "465", "false");
        assertOAuth(profile, "https://oauth2.googleapis.com/token");
    }

    @Test
    public void outlookUsesTlsAndMicrosoftOAuth() {
        Element profile = profile("id", "outlook");
        assertServer(profile, "imap", "outlook.office365.com", "993", "false");
        assertServer(profile, "smtp", "smtp.office365.com", "587", "true");
        assertOAuth(profile, "https://login.microsoftonline.com/{tenant}/oauth2/v2.0/token");
    }

    @Test
    public void yandexUsesTlsAndYandexOAuth() {
        Element profile = profile("id", "yandex");
        assertServer(profile, "imap", "imap.yandex.com", "993", "false");
        assertServer(profile, "smtp", "smtp.yandex.com", "465", "false");
        assertOAuth(profile, "https://oauth.yandex.com/token");
    }

    @Test
    public void mailRuUsesTlsAndMailRuOAuth() {
        Element profile = profile("id", "mailru");
        assertServer(profile, "imap", "imap.mail.ru", "993", "false");
        assertServer(profile, "smtp", "smtp.mail.ru", "465", "false");
        assertOAuth(profile, "https://oauth.mail.ru/token");
    }

    @Test
    public void ramblerUsesTls() {
        Element profile = profile("name", "Rambler.ru");
        assertServer(profile, "imap", "imap.rambler.ru", "993", "false");
        assertServer(profile, "smtp", "smtp.rambler.ru", "465", "false");
    }

    private static Element profile(String attribute, String value) {
        for (int i = 0; i < providers.getLength(); i++) {
            Element provider = (Element) providers.item(i);
            if (value.equals(provider.getAttribute(attribute))) {
                return provider;
            }
        }
        throw new AssertionError("Missing provider profile " + value);
    }

    private static void assertServer(Element provider, String protocol, String host, String port, String startTls) {
        Element server = child(provider, protocol);
        assertEquals(host, server.getAttribute("host"));
        assertEquals(port, server.getAttribute("port"));
        assertEquals(startTls, server.getAttribute("starttls"));
    }

    private static void assertOAuth(Element provider, String tokenEndpoint) {
        Element oauth = child(provider, "oauth");
        assertEquals("true", oauth.getAttribute("enabled"));
        assertEquals(tokenEndpoint, oauth.getAttribute("tokenEndpoint"));
    }

    private static Element child(Element parent, String name) {
        Element element = (Element) parent.getElementsByTagName(name).item(0);
        assertNotNull("Missing " + name, element);
        return element;
    }
}
