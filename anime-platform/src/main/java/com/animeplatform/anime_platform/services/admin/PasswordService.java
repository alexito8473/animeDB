package com.animeplatform.anime_platform.services.admin;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.HexFormat;

@Service
public class PasswordService {

    private static final String UPPER = "ABCDEFGHJKLMNPQRSTUVWXYZ";
    private static final String LOWER = "abcdefghijkmnopqrstuvwxyz";
    private static final String DIGITS = "23456789";
    private static final String SYMBOLS = "!@#$%&*?";
    private static final String ALPHABET = UPPER + LOWER + DIGITS + SYMBOLS;

    private final PasswordEncoder passwordEncoder;
    private final SecureRandom secureRandom = new SecureRandom();

    public PasswordService(PasswordEncoder passwordEncoder) {
        this.passwordEncoder = passwordEncoder;
    }

    public String generate() {
        return generate(20);
    }

    public String generate(int length) {
        int size = Math.max(length, 16);
        StringBuilder builder = new StringBuilder(size);
        builder.append(randomFrom(UPPER));
        builder.append(randomFrom(LOWER));
        builder.append(randomFrom(DIGITS));
        builder.append(randomFrom(SYMBOLS));
        for (int i = 4; i < size; i++) {
            builder.append(randomFrom(ALPHABET));
        }
        // Mezcla los caracteres para que los primeros no sigan siempre el mismo patrón.
        char[] chars = builder.toString().toCharArray();
        for (int i = chars.length - 1; i > 0; i--) {
            int j = secureRandom.nextInt(i + 1);
            char tmp = chars[i];
            chars[i] = chars[j];
            chars[j] = tmp;
        }
        return new String(chars);
    }

    public String hash(String rawPassword) {
        return passwordEncoder.encode(rawPassword);
    }

    public boolean matches(String rawPassword, String hash) {
        if (rawPassword == null || hash == null || hash.isBlank()) {
            return false;
        }
        return passwordEncoder.matches(rawPassword, hash);
    }

    public void validate(String password, String username, String email) {
        if (password == null || password.length() < 12) {
            throw new BadRequestException("La contraseña debe tener al menos 12 caracteres");
        }
        if (password.length() > 128) {
            throw new BadRequestException("La contraseña no puede superar los 128 caracteres");
        }
        if (password.isBlank()) {
            throw new BadRequestException("La contraseña no puede estar vacía");
        }
        String lower = password.toLowerCase();
        if (lower.equals("contraseña123") || lower.equals("password123") || lower.equals("123456789012")) {
            throw new BadRequestException("Esa contraseña es demasiado común");
        }
        if (username != null && !username.isBlank() && lower.contains(username.toLowerCase())) {
            throw new BadRequestException("La contraseña no puede contener el nombre de usuario");
        }
        if (email != null && email.contains("@")) {
            String localPart = email.substring(0, email.indexOf('@')).toLowerCase();
            if (localPart.length() >= 3 && lower.contains(localPart)) {
                throw new BadRequestException("La contraseña no puede contener el correo");
            }
        }
    }

    public String sha256Hex(String value) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(digest.digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 no está disponible", ex);
        }
    }

    public boolean tokenMatches(String rawToken, String expectedHash) {
        if (rawToken == null || expectedHash == null) {
            return false;
        }
        return MessageDigest.isEqual(
                sha256Hex(rawToken).getBytes(StandardCharsets.UTF_8),
                expectedHash.getBytes(StandardCharsets.UTF_8)
        );
    }

    public String randomToken() {
        byte[] bytes = new byte[32];
        secureRandom.nextBytes(bytes);
        return HexFormat.of().formatHex(bytes);
    }

    private char randomFrom(String source) {
        return source.charAt(secureRandom.nextInt(source.length()));
    }
}
