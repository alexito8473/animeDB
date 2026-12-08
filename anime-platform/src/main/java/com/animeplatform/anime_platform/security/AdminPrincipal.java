package com.animeplatform.anime_platform.security;

import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.userdetails.UserDetails;

import java.io.Serial;
import java.io.Serializable;
import java.security.Principal;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * Principal ligero que se guarda en la sesión. No contiene el hash de la
 * contraseña: la autenticación se valida contra la base de datos y en la sesión
 * solo queda la identidad y los permisos.
 */
public record AdminPrincipal(
        Long id,
        String username,
        String email,
        String displayName,
        String roleCode,
        int roleLevel,
        boolean mustChangePassword,
        long passwordVersion,
        Set<String> permissions
) implements UserDetails, Principal, Serializable {

    @Serial
    private static final long serialVersionUID = 1L;

    public AdminPrincipal {
        permissions = permissions == null ? Set.of() : Set.copyOf(new LinkedHashSet<>(permissions));
    }

    @Override
    public Collection<? extends GrantedAuthority> getAuthorities() {
        List<GrantedAuthority> authorities = new ArrayList<>(permissions.size() + 1);
        authorities.add(new SimpleGrantedAuthority("ROLE_" + roleCode));
        for (String permission : permissions) {
            authorities.add(new SimpleGrantedAuthority(permission));
        }
        return List.copyOf(authorities);
    }

    @Override
    public String getPassword() {
        return null;
    }

    @Override
    public String getUsername() {
        return username;
    }

    @Override
    public String getName() {
        return username;
    }

    @Override
    public boolean isAccountNonExpired() {
        return true;
    }

    @Override
    public boolean isAccountNonLocked() {
        return true;
    }

    @Override
    public boolean isCredentialsNonExpired() {
        return true;
    }

    @Override
    public boolean isEnabled() {
        return true;
    }
}
