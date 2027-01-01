package com.animeplatform.anime_platform.services.qr;

/**
 * Tipo de sesión que autoriza un código QR. La cuenta pública y la sesión de
 * administración son independientes y nunca deben poder cruzarse.
 */
public enum QrLoginKind {
    ACCOUNT,
    ADMIN
}
