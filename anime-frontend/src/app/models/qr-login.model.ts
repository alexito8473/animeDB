/** Sección a la que pertenece un código QR de inicio de sesión. */
export type QrLoginKind = 'account' | 'admin';

export type QrLoginStatus = 'PENDING' | 'CONFIRMED' | 'EXPIRED';

export interface QrLoginStartRequest {
  rememberMe: boolean;
}

/**
 * Ticket temporal para mostrar un QR. `claimToken` solo permanece en este
 * dispositivo y nunca se codifica en la imagen.
 */
export interface QrLoginStartResponse {
  ticket: string;
  claimToken: string;
  qrData: string;
  expiresAt: string;
  pollIntervalMillis: number;
}

export interface QrLoginPollRequest {
  ticket: string;
  claimToken: string;
}

export interface QrLoginPollResponse<T> {
  status: QrLoginStatus;
  session?: T | null;
  expiresAt?: string | null;
}

export interface QrLoginApproveRequest {
  qr: string;
}

export interface QrLoginApproveResponse {
  status: string;
  expiresAt: string;
}

export interface QrLoginPayloadValidation {
  valid: boolean;
  raw: string;
  code: string | null;
  error: string | null;
}

const RAW_QR_CODE = /^[0-9a-fA-F]{64}$/;

/**
 * Valida el contenido escaneado de un QR de AnimeDB y comprueba que pertenece
 * a la sección esperada. Replica la validación del backend y de la app Flutter
 * para dar un aviso claro antes de llamar al endpoint de autorización.
 */
export function validateQrLoginPayload(
  input: string,
  expectedKind: QrLoginKind,
): QrLoginPayloadValidation {
  const raw = input.trim();
  if (!raw) {
    return {
      valid: false,
      raw: '',
      code: null,
      error: 'El código QR está vacío.',
    };
  }

  if (RAW_QR_CODE.test(raw)) {
    return { valid: true, raw, code: raw.toLowerCase(), error: null };
  }

  const invalid = {
    valid: false,
    raw: '',
    code: null,
    error: 'Este código QR no pertenece a AnimeDB o está dañado.',
  } as const;

  const scheme = /^([a-zA-Z][a-zA-Z0-9+.-]*):/.exec(raw);
  if (!scheme || scheme[1].toLowerCase() !== 'animedb') {
    return { ...invalid };
  }
  let url: URL;
  try {
    url = new URL(raw);
  } catch {
    return { ...invalid };
  }
  if (
    url.host.toLowerCase() !== 'auth' ||
    url.pathname !== '/qr' ||
    url.hash
  ) {
    return { ...invalid };
  }

  const type = url.searchParams.get('type')?.toLowerCase() ?? null;
  const code = url.searchParams.get('code');
  if (
    (type !== 'account' && type !== 'admin') ||
    code === null ||
    !RAW_QR_CODE.test(code)
  ) {
    return { ...invalid };
  }
  if (type !== expectedKind) {
    return {
      valid: false,
      raw: '',
      code: null,
      error:
        expectedKind === 'account'
          ? 'Este código QR es para el acceso de administración. Ábrelo desde la pestaña Administración.'
          : 'Este código QR es para una cuenta de usuario. Ábrelo desde la pestaña Cuenta.',
    };
  }

  return { valid: true, raw, code: code.toLowerCase(), error: null };
}
