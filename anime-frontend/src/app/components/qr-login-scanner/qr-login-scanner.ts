import { HttpErrorResponse } from '@angular/common/http';
import { isPlatformBrowser } from '@angular/common';
import {
  AfterViewInit,
  Component,
  ElementRef,
  OnDestroy,
  PLATFORM_ID,
  ViewChild,
  computed,
  inject,
  input,
  output,
  signal,
} from '@angular/core';
import { RouterLink } from '@angular/router';
import { Observable, Subscription } from 'rxjs';

import { extractServerMessage } from '../../core/error.interceptor';
import {
  QrLoginKind,
  validateQrLoginPayload,
} from '../../models/qr-login.model';
import {
  QrCameraError,
  QrCameraScanner,
} from '../../services/qr-camera-scanner.service';

export type QrLoginApproveFn = (qr: string) => Observable<unknown>;

/**
 * Escáner de cámara para autorizar el inicio de sesión de otro dispositivo con
 * un código QR de AnimeDB. Requiere una sesión activa del tipo correspondiente
 * (cuenta o administración), por eso vive dentro del panel ya autenticado.
 */
@Component({
  imports: [RouterLink],
  selector: 'app-qr-login-scanner',
  styleUrl: './qr-login-scanner.scss',
  templateUrl: './qr-login-scanner.html',
})
export class QrLoginScanner implements AfterViewInit, OnDestroy {
  private readonly camera = inject(QrCameraScanner);
  private readonly platformId = inject(PLATFORM_ID);

  readonly kind = input.required<QrLoginKind>();
  readonly approveRequest = input.required<QrLoginApproveFn>();
  readonly backLink = input('/');

  readonly approved = output<void>();

  @ViewChild('video')
  private videoRef?: ElementRef<HTMLVideoElement>;

  readonly starting = signal(false);
  readonly running = signal(false);
  readonly busy = signal(false);
  readonly approvedState = signal(false);
  readonly errorMessage = signal('');
  readonly notice = signal('');
  readonly pendingCode = signal<string | null>(null);

  readonly isAccount = computed(() => this.kind() === 'account');
  readonly title = computed(() =>
    this.isAccount()
      ? 'Escanear QR de tu cuenta'
      : 'Escanear QR de administración',
  );
  readonly instructions = computed(() =>
    this.isAccount()
      ? 'Apunta la cámara al QR que muestra la pantalla donde quieres iniciar tu cuenta.'
      : 'Apunta la cámara al QR que muestra la pantalla de acceso de administración.',
  );
  readonly pendingQuestion = computed(() =>
    this.isAccount()
      ? 'Se iniciará sesión en tu cuenta de AnimeDB en el dispositivo que muestra este código QR.'
      : 'Se iniciará una sesión de administración de AnimeDB en el dispositivo que muestra este código QR.',
  );
  readonly successTitle = computed(() =>
    this.isAccount()
      ? 'Inicio de sesión autorizado'
      : 'Acceso de administración autorizado',
  );
  readonly successMessage = computed(() =>
    this.isAccount()
      ? 'Tu cuenta ya está iniciada en el dispositivo que mostraba el código QR.'
      : 'El panel de administración ya está iniciado en el dispositivo que mostraba el código QR.',
  );

  private approveSub: Subscription | null = null;
  private destroyed = false;
  /**
   * Último QR cancelado o rechazado por el servidor. Se ignora mientras siga
   * delante de la cámara para que el bucle de lectura no reabra el diálogo.
   */
  private ignoredValue: string | null = null;

  ngAfterViewInit(): void {
    if (isPlatformBrowser(this.platformId)) {
      void this.startCamera();
    }
  }

  ngOnDestroy(): void {
    this.destroyed = true;
    this.approveSub?.unsubscribe();
    this.approveSub = null;
    this.camera.stop();
  }

  async startCamera(): Promise<void> {
    if (
      this.starting() ||
      this.running() ||
      this.approvedState() ||
      this.pendingCode() !== null
    ) {
      return;
    }
    const video = this.videoRef?.nativeElement;
    if (!video) {
      return;
    }
    this.ignoredValue = null;
    this.errorMessage.set('');
    this.notice.set('');
    this.starting.set(true);
    try {
      await this.camera.start(video, (value) => this.onDetected(value));
      if (this.destroyed) {
        return;
      }
      this.running.set(true);
    } catch (error) {
      if (this.destroyed) {
        return;
      }
      this.running.set(false);
      this.errorMessage.set(this.cameraErrorMessage(error));
    } finally {
      if (!this.destroyed) {
        this.starting.set(false);
      }
    }
  }

  onDetected(value: string): void {
    if (
      this.destroyed ||
      this.busy() ||
      this.approvedState() ||
      this.pendingCode() !== null
    ) {
      return;
    }
    const candidate = value.trim();
    if (!candidate) {
      return;
    }
    if (this.ignoredValue !== null) {
      if (candidate === this.ignoredValue) {
        return;
      }
      this.ignoredValue = null;
    }
    const validation = validateQrLoginPayload(candidate, this.kind());
    if (!validation.valid) {
      const message = validation.error ?? 'Este código QR no es válido.';
      if (this.notice() !== message) {
        this.notice.set(message);
      }
      return;
    }
    this.notice.set('');
    this.errorMessage.set('');
    this.pendingCode.set(validation.raw);
  }

  cancelPending(): void {
    if (this.busy()) {
      return;
    }
    this.ignoredValue = this.pendingCode();
    this.pendingCode.set(null);
    this.notice.set('');
  }

  confirmApprove(): void {
    const raw = this.pendingCode();
    if (!raw || this.busy() || this.approvedState()) {
      return;
    }
    this.busy.set(true);
    this.errorMessage.set('');
    this.notice.set('');
    this.approveSub?.unsubscribe();
    this.approveSub = this.approveRequest()(raw).subscribe({
      next: () => {
        this.approveSub = null;
        this.busy.set(false);
        this.pendingCode.set(null);
        this.running.set(false);
        this.camera.stop();
        this.approvedState.set(true);
        this.approved.emit();
      },
      error: (error: unknown) => {
        this.approveSub = null;
        this.busy.set(false);
        this.ignoredValue = raw;
        this.pendingCode.set(null);
        this.errorMessage.set(this.approveErrorMessage(error));
      },
    });
  }

  private cameraErrorMessage(error: unknown): string {
    if (error instanceof QrCameraError) {
      switch (error.code) {
        case 'insecure':
          return 'La cámara solo está disponible en conexiones seguras (HTTPS o localhost).';
        case 'permission-denied':
          return 'Permiso de cámara denegado. Actívalo en los ajustes del navegador para escanear el QR.';
        case 'no-camera':
          return 'Este dispositivo no tiene una cámara disponible para escanear el QR.';
        case 'busy':
          return 'No se pudo acceder a la cámara porque está ocupada por otra aplicación.';
        case 'unsupported':
          return 'El escaneo con cámara no está disponible en este navegador. Usa AnimeDB en otro dispositivo con cámara.';
        default:
          return 'No se pudo iniciar la cámara. Inténtalo de nuevo.';
      }
    }
    return 'No se pudo iniciar la cámara. Comprueba los permisos e inténtalo de nuevo.';
  }

  private approveErrorMessage(error: unknown): string {
    if (error instanceof HttpErrorResponse) {
      const serverMessage = extractServerMessage(error);
      if (serverMessage) {
        return serverMessage;
      }
      if (error.status === 0) {
        return 'No se pudo conectar con el servidor. Comprueba tu conexión e inténtalo de nuevo.';
      }
      if (error.status === 401) {
        return 'Tu sesión ha caducado. Vuelve a iniciar sesión para autorizar el acceso.';
      }
      if (error.status === 403) {
        return 'No tienes permisos para autorizar este acceso.';
      }
      if (error.status === 429) {
        return 'Demasiados intentos. Espera un momento antes de volver a probar.';
      }
      if (error.status >= 500) {
        return 'El servidor no está disponible en este momento. Inténtalo de nuevo más tarde.';
      }
    }
    return 'No se pudo autorizar el código QR. Inténtalo de nuevo.';
  }
}
