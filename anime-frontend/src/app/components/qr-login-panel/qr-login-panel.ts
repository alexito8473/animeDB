import { HttpErrorResponse } from '@angular/common/http';
import {
  Component,
  OnDestroy,
  OnInit,
  computed,
  inject,
  input,
  output,
  signal,
} from '@angular/core';
import { DomSanitizer, SafeHtml } from '@angular/platform-browser';
import { Observable, Subscription } from 'rxjs';
import * as QRCode from 'qrcode';

import { extractServerMessage } from '../../core/error.interceptor';
import {
  QrLoginKind,
  QrLoginPollRequest,
  QrLoginPollResponse,
  QrLoginStartResponse,
} from '../../models/qr-login.model';

export type QrLoginStartFn = (
  rememberMe: boolean,
) => Observable<QrLoginStartResponse>;

export type QrLoginPollFn = (
  ticket: QrLoginPollRequest,
) => Observable<QrLoginPollResponse<unknown>>;

/**
 * Muestra un QR temporal de inicio de sesión y consulta su estado hasta que otro
 * dispositivo autenticado lo autoriza, caduca o se genera uno nuevo.
 */
@Component({
  imports: [],
  selector: 'app-qr-login-panel',
  styleUrl: './qr-login-panel.scss',
  templateUrl: './qr-login-panel.html',
})
export class QrLoginPanel implements OnInit, OnDestroy {
  private readonly sanitizer = inject(DomSanitizer);

  readonly kind = input.required<QrLoginKind>();
  readonly initialRememberMe = input(true);
  readonly startRequest = input.required<QrLoginStartFn>();
  readonly pollRequest = input.required<QrLoginPollFn>();

  readonly confirmed = output<void>();
  readonly usePassword = output<void>();

  readonly remember = signal(true);
  readonly loading = signal(true);
  readonly expired = signal(false);
  readonly errorMessage = signal('');
  readonly qrSvg = signal<SafeHtml | null>(null);
  readonly secondsLeft = signal(0);
  readonly totalSeconds = signal(0);

  readonly isAccount = computed(() => this.kind() === 'account');
  readonly instructions = computed(() =>
    this.isAccount()
      ? 'Abre AnimeDB en tu otro dispositivo (app o web) con tu cuenta iniciada, entra en la pestaña Cuenta y pulsa «Escanear QR».'
      : 'Abre AnimeDB en tu otro dispositivo (app o web) con una sesión de administrador, entra en la pestaña Administración y pulsa «Escanear QR».',
  );
  readonly switchPasswordLabel = computed(() =>
    this.isAccount()
      ? 'Usar correo y contraseña'
      : 'Usar usuario y contraseña',
  );
  readonly hasCountdown = computed(() => this.totalSeconds() > 0);
  readonly countdown = computed(() => {
    const seconds = this.secondsLeft();
    const minutes = Math.floor(seconds / 60);
    const rest = String(seconds % 60).padStart(2, '0');
    return `${minutes}:${rest}`;
  });
  readonly progressPercent = computed(() => {
    const total = this.totalSeconds();
    if (total <= 0) {
      return 0;
    }
    const percent = Math.round((this.secondsLeft() / total) * 100);
    return Math.max(0, Math.min(100, percent));
  });

  private ticket: QrLoginStartResponse | null = null;
  private expiresAtMs: number | null = null;
  private epoch = 0;
  private pollTimer: ReturnType<typeof setTimeout> | null = null;
  private countdownTimer: ReturnType<typeof setInterval> | null = null;
  private startSub: Subscription | null = null;
  private pollSub: Subscription | null = null;

  ngOnInit(): void {
    this.remember.set(this.initialRememberMe());
    this.start();
  }

  ngOnDestroy(): void {
    this.epoch += 1;
    this.stopTimers();
    this.startSub?.unsubscribe();
    this.pollSub?.unsubscribe();
  }

  onRememberChange(event: Event): void {
    const checked = (event.target as HTMLInputElement).checked;
    if (checked === this.remember()) {
      return;
    }
    this.remember.set(checked);
    this.start();
  }

  start(): void {
    const epoch = ++this.epoch;
    this.stopTimers();
    this.startSub?.unsubscribe();
    this.pollSub?.unsubscribe();
    this.startSub = null;
    this.pollSub = null;
    this.ticket = null;
    this.expiresAtMs = null;
    this.loading.set(true);
    this.expired.set(false);
    this.errorMessage.set('');
    this.qrSvg.set(null);
    this.secondsLeft.set(0);
    this.totalSeconds.set(0);

    this.startSub = this.startRequest()(this.remember()).subscribe({
      next: (ticket) => {
        if (epoch !== this.epoch) {
          return;
        }
        void this.applyTicket(ticket, epoch);
      },
      error: (error: unknown) => {
        if (epoch !== this.epoch) {
          return;
        }
        this.loading.set(false);
        this.errorMessage.set(this.describeError(error));
      },
    });
  }

  private async applyTicket(
    ticket: QrLoginStartResponse,
    epoch: number,
  ): Promise<void> {
    const expires = Date.parse(ticket.expiresAt);
    const hasExpiry = Number.isFinite(expires);
    const remaining = hasExpiry
      ? Math.max(0, Math.ceil((expires - Date.now()) / 1000))
      : 0;
    if (hasExpiry && remaining <= 0) {
      this.loading.set(false);
      this.markExpired();
      return;
    }

    try {
      const svg = await QRCode.toString(ticket.qrData, {
        type: 'svg',
        margin: 1,
        width: 224,
        errorCorrectionLevel: 'M',
      });
      if (epoch !== this.epoch) {
        return;
      }
      this.ticket = ticket;
      this.qrSvg.set(this.sanitizer.bypassSecurityTrustHtml(svg));
      this.loading.set(false);
      if (hasExpiry) {
        this.expiresAtMs = expires;
        this.totalSeconds.set(remaining);
        this.secondsLeft.set(remaining);
        this.startCountdown(epoch);
      }
      this.schedulePoll(epoch, this.pollInterval(ticket));
    } catch {
      if (epoch !== this.epoch) {
        return;
      }
      this.loading.set(false);
      this.errorMessage.set(
        'No se pudo generar la imagen del código QR. Inténtalo de nuevo.',
      );
    }
  }

  private pollInterval(ticket: QrLoginStartResponse): number {
    const raw = Number(ticket.pollIntervalMillis);
    if (!Number.isFinite(raw) || raw <= 0) {
      return 1500;
    }
    return Math.max(500, raw);
  }

  private schedulePoll(epoch: number, delay: number): void {
    this.clearPollTimer();
    this.pollTimer = setTimeout(() => {
      this.pollTimer = null;
      this.pollOnce(epoch);
    }, delay);
  }

  private pollOnce(epoch: number): void {
    if (epoch !== this.epoch || this.expired()) {
      return;
    }
    const ticket = this.ticket;
    if (!ticket) {
      return;
    }
    this.pollSub?.unsubscribe();
    this.pollSub = this.pollRequest()({
      ticket: ticket.ticket,
      claimToken: ticket.claimToken,
    }).subscribe({
      next: (result) => {
        if (epoch !== this.epoch) {
          return;
        }
        if (result.status === 'PENDING') {
          this.schedulePoll(epoch, this.pollInterval(ticket));
          return;
        }
        if (result.status === 'EXPIRED') {
          this.markExpired();
          return;
        }
        if (result.status === 'CONFIRMED') {
          if (!result.session) {
            this.stopTimers();
            this.errorMessage.set(
              'El servidor confirmó el acceso pero no devolvió la sesión. Genera un código nuevo.',
            );
            return;
          }
          this.stopTimers();
          this.epoch += 1;
          this.confirmed.emit();
          return;
        }
        this.stopTimers();
        this.errorMessage.set(
          'El servidor devolvió un estado desconocido. Genera un código nuevo.',
        );
      },
      error: (error: unknown) => {
        if (epoch !== this.epoch) {
          return;
        }
        this.stopTimers();
        this.errorMessage.set(this.describeError(error));
      },
    });
  }

  private startCountdown(epoch: number): void {
    this.clearCountdownTimer();
    this.countdownTimer = setInterval(() => {
      if (epoch !== this.epoch) {
        return;
      }
      this.updateCountdown();
    }, 1000);
  }

  private updateCountdown(): void {
    const deadline = this.expiresAtMs;
    if (deadline === null) {
      return;
    }
    const remaining = Math.max(0, Math.ceil((deadline - Date.now()) / 1000));
    if (remaining <= 0) {
      this.markExpired();
      return;
    }
    if (remaining !== this.secondsLeft()) {
      this.secondsLeft.set(remaining);
    }
  }

  private markExpired(): void {
    if (this.expired()) {
      return;
    }
    this.epoch += 1;
    this.stopTimers();
    this.pollSub?.unsubscribe();
    this.pollSub = null;
    this.qrSvg.set(null);
    this.loading.set(false);
    this.expired.set(true);
    this.secondsLeft.set(0);
  }

  private clearPollTimer(): void {
    if (this.pollTimer !== null) {
      clearTimeout(this.pollTimer);
      this.pollTimer = null;
    }
  }

  private clearCountdownTimer(): void {
    if (this.countdownTimer !== null) {
      clearInterval(this.countdownTimer);
      this.countdownTimer = null;
    }
  }

  private stopTimers(): void {
    this.clearPollTimer();
    this.clearCountdownTimer();
  }

  private describeError(error: unknown): string {
    if (error instanceof HttpErrorResponse) {
      const serverMessage = extractServerMessage(error);
      if (serverMessage) {
        return serverMessage;
      }
      if (error.status === 0) {
        return 'No se pudo conectar con el servidor. Comprueba tu conexión e inténtalo de nuevo.';
      }
      if (error.status === 429) {
        return 'Demasiados intentos. Espera un momento antes de volver a probar.';
      }
      if (error.status >= 500) {
        return 'El servidor no está disponible en este momento. Inténtalo de nuevo más tarde.';
      }
    }
    return 'No se pudo consultar el código QR. Inténtalo de nuevo.';
  }
}
