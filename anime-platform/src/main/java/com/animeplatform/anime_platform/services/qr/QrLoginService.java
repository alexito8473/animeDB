package com.animeplatform.anime_platform.services.qr;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.config.exceptions.TooManyRequestsException;
import com.animeplatform.anime_platform.dtos.qr.QrLoginApproveResponse;
import com.animeplatform.anime_platform.dtos.qr.QrLoginStartResponse;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.net.URI;
import java.net.URLDecoder;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.HexFormat;
import java.util.Locale;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Pattern;

/**
 * Gestiona tickets temporales para iniciar sesión escaneando un QR.
 *
 * <p>El QR solo contiene un código de aprobación de alta entropía. El
 * dispositivo que lo muestra conserva además un token distinto para reclamar
 * la sesión, de modo que fotografiar el QR no permite robar la sesión
 * resultante. Los códigos se guardan hasheados, caducan y son de un solo uso.
 * El estado vive en memoria: un reinicio invalida los QR pendientes, algo
 * aceptable porque el usuario puede generar otro al instante.</p>
 */
@Service
public class QrLoginService {

    private static final int MAX_TICKETS = 10_000;
    private static final long POLL_INTERVAL_MILLIS = 1_500L;
    private static final String QR_SCHEME = "animedb";
    private static final String QR_AUTHORITY = "auth";
    private static final String QR_PATH = "/qr";
    private static final Pattern RAW_CODE = Pattern.compile("[0-9a-f]{64}");

    private final Duration ttl;
    private final Clock clock;
    private final SecureRandom secureRandom = new SecureRandom();
    private final Map<String, Ticket> tickets = new ConcurrentHashMap<>();
    private final Map<String, String> codeIndex = new ConcurrentHashMap<>();

    @Autowired
    public QrLoginService(@Value("${app.qr-login.ttl:2m}") Duration ttl) {
        this(ttl, Clock.systemUTC());
    }

    QrLoginService(Duration ttl, Clock clock) {
        this.ttl = ttl;
        this.clock = clock;
    }

    public QrLoginStartResponse start(QrLoginKind kind, boolean rememberMe) {
        purgeExpired();
        if (tickets.size() >= MAX_TICKETS) {
            throw new TooManyRequestsException(
                    "Hay demasiados códigos QR pendientes. Espera unos minutos e inténtalo de nuevo."
            );
        }

        String ticketId = randomHex(18);
        String code = randomHex(32);
        String claimToken = randomHex(32);
        Instant expiresAt = Instant.now(clock).plus(ttl);
        Ticket ticket = new Ticket(
                ticketId,
                kind,
                sha256(code),
                sha256(claimToken),
                rememberMe,
                expiresAt
        );
        tickets.put(ticketId, ticket);
        codeIndex.put(ticket.codeHash(), ticketId);

        String qrData = QR_SCHEME + "://" + QR_AUTHORITY + QR_PATH
                + "?type=" + kind.name().toLowerCase(Locale.ROOT)
                + "&code=" + code;
        return new QrLoginStartResponse(
                ticketId,
                claimToken,
                qrData,
                OffsetDateTime.ofInstant(expiresAt, ZoneOffset.UTC),
                POLL_INTERVAL_MILLIS
        );
    }

    public QrLoginApproveResponse approve(QrLoginKind kind, String qrPayload, Long principalId) {
        if (principalId == null) {
            throw new BadRequestException("No se pudo identificar la cuenta que autoriza el acceso");
        }
        String code = extractCode(kind, qrPayload);
        String ticketId = codeIndex.get(sha256(code));
        if (ticketId == null) {
            throw invalidOrExpired();
        }
        Ticket ticket = tickets.get(ticketId);
        if (ticket == null) {
            throw invalidOrExpired();
        }

        synchronized (ticket) {
            if (ticket.kind != kind) {
                throw new BadRequestException("Este código QR no es válido para esta sección.");
            }
            if (isExpired(ticket)) {
                markExpired(ticket);
                throw new BadRequestException("El código QR ha caducado. Genera uno nuevo.");
            }
            if (ticket.status != TicketStatus.PENDING) {
                throw new ConflictException("Este código QR ya se ha utilizado. Genera uno nuevo.");
            }
            ticket.status = TicketStatus.CONFIRMED;
            ticket.principalId = principalId;
            return new QrLoginApproveResponse(
                    "CONFIRMED",
                    OffsetDateTime.ofInstant(ticket.expiresAt, ZoneOffset.UTC)
            );
        }
    }

    public QrLoginPollResult claim(QrLoginKind kind, String ticketId, String claimToken) {
        if (ticketId == null || ticketId.isBlank() || claimToken == null || claimToken.isBlank()) {
            throw invalidOrExpired();
        }
        Ticket ticket = tickets.get(ticketId);
        if (ticket == null) {
            throw invalidOrExpired();
        }
        if (!ticket.kind.equals(kind)) {
            throw new BadRequestException("Este código QR no es válido para esta sección.");
        }
        if (!constantTimeEquals(ticket.claimHash(), sha256(claimToken))) {
            throw invalidOrExpired();
        }

        synchronized (ticket) {
            if (isExpired(ticket)) {
                markExpired(ticket);
                return new QrLoginPollResult(
                        QrLoginStatus.EXPIRED,
                        null,
                        ticket.rememberMe,
                        ticket.expiresAt
                );
            }
            return switch (ticket.status) {
                case PENDING -> new QrLoginPollResult(
                        QrLoginStatus.PENDING,
                        null,
                        ticket.rememberMe,
                        ticket.expiresAt
                );
                case CONFIRMED -> {
                    ticket.status = TicketStatus.CONSUMED;
                    codeIndex.remove(ticket.codeHash());
                    yield new QrLoginPollResult(
                            QrLoginStatus.CONFIRMED,
                            ticket.principalId,
                            ticket.rememberMe,
                            ticket.expiresAt
                    );
                }
                case CONSUMED -> throw invalidOrExpired();
            };
        }
    }

    private String extractCode(QrLoginKind kind, String payload) {
        if (payload == null || payload.isBlank()) {
            throw invalidOrExpired();
        }
        String trimmed = payload.trim();
        if (RAW_CODE.matcher(trimmed).matches()) {
            return trimmed;
        }

        URI uri;
        try {
            uri = URI.create(trimmed);
        } catch (IllegalArgumentException ex) {
            throw invalidOrExpired();
        }
        if (!QR_SCHEME.equalsIgnoreCase(uri.getScheme())
                || uri.getHost() == null
                || !QR_AUTHORITY.equalsIgnoreCase(uri.getHost())
                || !QR_PATH.equals(uri.getPath())) {
            throw invalidOrExpired();
        }

        String type = null;
        String code = null;
        String query = uri.getRawQuery();
        if (query != null && !query.isBlank()) {
            for (String pair : query.split("&")) {
                int separator = pair.indexOf('=');
                if (separator <= 0) {
                    continue;
                }
                String key = URLDecoder.decode(pair.substring(0, separator), StandardCharsets.UTF_8);
                String value = URLDecoder.decode(pair.substring(separator + 1), StandardCharsets.UTF_8);
                if ("type".equals(key)) {
                    type = value;
                } else if ("code".equals(key)) {
                    code = value;
                }
            }
        }

        if (type == null || !type.equalsIgnoreCase(kind.name())) {
            throw new BadRequestException("Este código QR no es válido para esta sección.");
        }
        if (code == null || !RAW_CODE.matcher(code).matches()) {
            throw invalidOrExpired();
        }
        return code;
    }

    private boolean isExpired(Ticket ticket) {
        return !Instant.now(clock).isBefore(ticket.expiresAt);
    }

    private void markExpired(Ticket ticket) {
        ticket.status = TicketStatus.CONSUMED;
        codeIndex.remove(ticket.codeHash());
    }

    private void purgeExpired() {
        Instant now = Instant.now(clock);
        tickets.entrySet().removeIf(entry -> {
            Ticket ticket = entry.getValue();
            if (now.isBefore(ticket.expiresAt)) {
                return false;
            }
            codeIndex.remove(ticket.codeHash(), entry.getKey());
            return true;
        });
    }

    private BadRequestException invalidOrExpired() {
        return new BadRequestException("El código QR no es válido o ha caducado. Genera uno nuevo.");
    }

    private String randomHex(int byteCount) {
        byte[] bytes = new byte[byteCount];
        secureRandom.nextBytes(bytes);
        return HexFormat.of().formatHex(bytes);
    }

    private String sha256(String value) {
        try {
            MessageDigest digest = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(digest.digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("SHA-256 no disponible", ex);
        }
    }

    private boolean constantTimeEquals(String expected, String actual) {
        return MessageDigest.isEqual(
                expected.getBytes(StandardCharsets.UTF_8),
                actual.getBytes(StandardCharsets.UTF_8)
        );
    }

    private enum TicketStatus {
        PENDING,
        CONFIRMED,
        CONSUMED
    }

    private static final class Ticket {
        private final String ticketId;
        private final QrLoginKind kind;
        private final String codeHash;
        private final String claimHash;
        private final boolean rememberMe;
        private final Instant expiresAt;
        private TicketStatus status = TicketStatus.PENDING;
        private Long principalId;

        private Ticket(
                String ticketId,
                QrLoginKind kind,
                String codeHash,
                String claimHash,
                boolean rememberMe,
                Instant expiresAt
        ) {
            this.ticketId = ticketId;
            this.kind = kind;
            this.codeHash = codeHash;
            this.claimHash = claimHash;
            this.rememberMe = rememberMe;
            this.expiresAt = expiresAt;
        }

        private String ticketId() {
            return ticketId;
        }

        private QrLoginKind kind() {
            return kind;
        }

        private String codeHash() {
            return codeHash;
        }

        private String claimHash() {
            return claimHash;
        }

        private boolean rememberMe() {
            return rememberMe;
        }

        private Instant expiresAt() {
            return expiresAt;
        }
    }
}
