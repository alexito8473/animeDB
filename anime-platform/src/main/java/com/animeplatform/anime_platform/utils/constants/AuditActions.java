package com.animeplatform.anime_platform.utils.constants;

import lombok.NoArgsConstructor;

@NoArgsConstructor
public final class AuditActions {

    public static final String LOGIN_SUCCESS = "LOGIN_SUCCESS";
    public static final String LOGIN_FAILED = "LOGIN_FAILED";
    public static final String LOGIN_LOCKED = "LOGIN_LOCKED";
    public static final String LOGIN_RATE_LIMITED = "LOGIN_RATE_LIMITED";
    public static final String LOGOUT = "LOGOUT";
    public static final String PASSWORD_CHANGED = "PASSWORD_CHANGED";
    public static final String PASSWORD_RESET_REQUESTED = "PASSWORD_RESET_REQUESTED";
    public static final String PASSWORD_RESET_RATE_LIMITED = "PASSWORD_RESET_RATE_LIMITED";
    public static final String PASSWORD_RESET_COMPLETED = "PASSWORD_RESET_COMPLETED";
    public static final String ADMIN_CREATED = "ADMIN_CREATED";
    public static final String ADMIN_UPDATED = "ADMIN_UPDATED";
    public static final String ADMIN_ACTIVATED = "ADMIN_ACTIVATED";
    public static final String ADMIN_DEACTIVATED = "ADMIN_DEACTIVATED";
    public static final String ADMIN_ROLE_CHANGED = "ADMIN_ROLE_CHANGED";
    public static final String ADMIN_PASSWORD_RESET = "ADMIN_PASSWORD_RESET";
    public static final String SUPER_ADMIN_CREATED = "SUPER_ADMIN_CREATED";
    public static final String SUPER_ADMIN_RECOVERED = "SUPER_ADMIN_RECOVERED";
    public static final String PRIMARY_TOKEN_CREATED = "PRIMARY_TOKEN_CREATED";
    public static final String PRIMARY_REGISTERED = "PRIMARY_REGISTERED";
    public static final String PRIMARY_REGISTRATION_REJECTED = "PRIMARY_REGISTRATION_REJECTED";
    public static final String ACCOUNT_UPDATED = "ACCOUNT_UPDATED";
    public static final String ACCOUNT_SUSPENDED = "ACCOUNT_SUSPENDED";
    public static final String ACCOUNT_REACTIVATED = "ACCOUNT_REACTIVATED";
    public static final String ACCOUNT_DELETED = "ACCOUNT_DELETED";
    public static final String ACCOUNT_PASSWORD_RESET = "ACCOUNT_PASSWORD_RESET";
    public static final String ACCOUNT_FORCE_PASSWORD_CHANGE = "ACCOUNT_FORCE_PASSWORD_CHANGE";
    public static final String ACCOUNT_SESSIONS_REVOKED = "ACCOUNT_SESSIONS_REVOKED";

}
