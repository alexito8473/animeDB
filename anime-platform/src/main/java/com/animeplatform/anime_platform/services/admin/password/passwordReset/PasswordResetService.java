package com.animeplatform.anime_platform.services.admin.password.passwordReset;

import com.animeplatform.anime_platform.config.exceptions.BadRequestException;
import com.animeplatform.anime_platform.models.AdminPasswordResetRequest;
import com.animeplatform.anime_platform.models.AdminPasswordResetToken;
import com.animeplatform.anime_platform.models.AdminUser;
import com.animeplatform.anime_platform.utils.constants.AuditActions;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;

public interface PasswordResetService {

    int TOKEN_MINUTES = 10;
    int ACCOUNT_DAILY_LIMIT = 10;
    int IP_DAILY_LIMIT = 20;
    int MIN_SECONDS_BETWEEN_REQUESTS = 60;

    void requestReset(String email, String ipAddress);

    AdminUser resetPassword(String rawToken, String newPassword);
}
