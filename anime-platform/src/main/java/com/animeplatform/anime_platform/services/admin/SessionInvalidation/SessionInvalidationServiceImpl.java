package com.animeplatform.anime_platform.services.admin.sessionInvalidation;

import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.session.FindByIndexNameSessionRepository;
import org.springframework.session.Session;
import org.springframework.stereotype.Service;

@Slf4j
@Service
public class SessionInvalidationServiceImpl implements SessionInvalidationService {

    private final ObjectProvider<FindByIndexNameSessionRepository<? extends Session>> repositoryProvider;

    public SessionInvalidationServiceImpl(
            ObjectProvider<FindByIndexNameSessionRepository<? extends Session>> repositoryProvider
    ) {
        this.repositoryProvider = repositoryProvider;
    }

    @Override
    public void invalidateAllFor(String username, String exceptSessionId) {
        FindByIndexNameSessionRepository<? extends Session> repository = repositoryProvider.getIfAvailable();
        if (repository == null || username == null) {
            return;
        }
        try {
            repository.findByPrincipalName(username).forEach((sessionId, session) -> {
                if (exceptSessionId == null || !exceptSessionId.equals(sessionId)) {
                    repository.deleteById(sessionId);
                }
            });
        } catch (Exception ex) {
            log.warn("No se pudieron invalidar las sesiones de {}: {}", username, ex.getMessage());
        }
    }

    @Override
    public void invalidateAllFor(Long adminUserId) {
        // Spring Session indexa por nombre de usuario, no por id. Los servicios
        // llaman a la variante con username; este método existe para dejar claro
        // el punto de extensión si en el futuro se añade otro índice.
        if (adminUserId == null) {
            log.debug("invalidateAllFor llamado sin id de administrador");
        }
    }
}

