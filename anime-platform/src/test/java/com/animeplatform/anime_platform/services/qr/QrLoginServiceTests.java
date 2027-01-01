package com.animeplatform.anime_platform.services.qr;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.config.exceptions.ConflictException;
import com.animeplatform.anime_platform.dtos.qr.QrLoginStartResponse;
import org.junit.jupiter.api.Test;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.ZoneId;
import java.time.ZoneOffset;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class QrLoginServiceTests {

    private final MutableClock clock = new MutableClock(Instant.parse("2026-01-01T10:00:00Z"));
    private final QrLoginService service = new QrLoginService(Duration.ofMinutes(2), clock);

    @Test
    void ticketRequiresApprovalAndCanOnlyBeClaimedOnce() {
        QrLoginStartResponse started = service.start(QrLoginKind.ACCOUNT, true);
        assertThat(started.qrData())
                .startsWith("animedb://auth/qr?type=account&code=")
                .contains(started.qrData().substring(started.qrData().indexOf("code=") + 5));
        assertThat(started.claimToken()).hasSize(64);

        QrLoginPollResult pending = service.claim(
                QrLoginKind.ACCOUNT,
                started.ticket(),
                started.claimToken()
        );
        assertThat(pending.status()).isEqualTo(QrLoginStatus.PENDING);
        assertThat(pending.principalId()).isNull();

        service.approve(QrLoginKind.ACCOUNT, started.qrData(), 42L);
        assertThatThrownBy(() -> service.approve(QrLoginKind.ACCOUNT, started.qrData(), 42L))
                .isInstanceOf(ConflictException.class);

        QrLoginPollResult confirmed = service.claim(
                QrLoginKind.ACCOUNT,
                started.ticket(),
                started.claimToken()
        );
        assertThat(confirmed.status()).isEqualTo(QrLoginStatus.CONFIRMED);
        assertThat(confirmed.principalId()).isEqualTo(42L);
        assertThat(confirmed.rememberMe()).isTrue();

        assertThatThrownBy(() -> service.claim(
                QrLoginKind.ACCOUNT,
                started.ticket(),
                started.claimToken()
        )).isInstanceOf(BadRequestException.class);
    }

    @Test
    void ticketExpiresAfterTtl() {
        QrLoginStartResponse started = service.start(QrLoginKind.ADMIN, false);
        clock.advance(Duration.ofSeconds(121));

        QrLoginPollResult expired = service.claim(
                QrLoginKind.ADMIN,
                started.ticket(),
                started.claimToken()
        );
        assertThat(expired.status()).isEqualTo(QrLoginStatus.EXPIRED);

        QrLoginStartResponse second = service.start(QrLoginKind.ADMIN, false);
        clock.advance(Duration.ofSeconds(121));
        assertThatThrownBy(() -> service.approve(QrLoginKind.ADMIN, second.qrData(), 7L))
                .isInstanceOf(BadRequestException.class);
    }

    @Test
    void rejectsWrongKindWrongClaimTokenAndInvalidPayload() {
        QrLoginStartResponse started = service.start(QrLoginKind.ACCOUNT, false);

        assertThatThrownBy(() -> service.approve(QrLoginKind.ADMIN, started.qrData(), 1L))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.approve(QrLoginKind.ACCOUNT, "texto arbitrario", 1L))
                .isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.claim(
                QrLoginKind.ADMIN,
                started.ticket(),
                started.claimToken()
        )).isInstanceOf(BadRequestException.class);
        assertThatThrownBy(() -> service.claim(
                QrLoginKind.ACCOUNT,
                started.ticket(),
                "0".repeat(64)
        )).isInstanceOf(BadRequestException.class);

        String rawCode = started.qrData().substring(started.qrData().indexOf("code=") + 5);
        service.approve(QrLoginKind.ACCOUNT, rawCode, 9L);
        assertThat(service.claim(QrLoginKind.ACCOUNT, started.ticket(), started.claimToken()).principalId())
                .isEqualTo(9L);
    }

    private static final class MutableClock extends Clock {
        private Instant instant;

        private MutableClock(Instant instant) {
            this.instant = instant;
        }

        private void advance(Duration duration) {
            instant = instant.plus(duration);
        }

        @Override
        public ZoneId getZone() {
            return ZoneOffset.UTC;
        }

        @Override
        public Clock withZone(ZoneId zone) {
            return this;
        }

        @Override
        public Instant instant() {
            return instant;
        }
    }
}
