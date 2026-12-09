package com.animeplatform.anime_platform.services.admin.password.passwordService;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.HexFormat;

public interface PasswordService {

    String UPPER = "ABCDEFGHJKLMNPQRSTUVWXYZ";
    String LOWER = "abcdefghijkmnopqrstuvwxyz";
    String DIGITS = "23456789";
    String SYMBOLS = "!@#$%&*?";
    String ALPHABET = UPPER + LOWER + DIGITS + SYMBOLS;


    String generate();

    String generate(int length);

    String hash(String rawPassword);

    boolean matches(String rawPassword, String hash);

    void validate(String password, String username, String email);

    String sha256Hex(String value);

    boolean tokenMatches(String rawToken, String expectedHash);

    String randomToken();
}
