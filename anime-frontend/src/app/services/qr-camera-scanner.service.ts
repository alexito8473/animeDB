import { Injectable } from '@angular/core';
import jsQR from 'jsqr';

export type QrCameraErrorCode =
  | 'unsupported'
  | 'insecure'
  | 'permission-denied'
  | 'no-camera'
  | 'busy'
  | 'unknown';

export class QrCameraError extends Error {
  constructor(
    readonly code: QrCameraErrorCode,
    message?: string,
  ) {
    super(message ?? code);
    this.name = 'QrCameraError';
  }
}

type WindowWithBarcodeDetector = Window & {
  BarcodeDetector?: new (options?: { formats?: string[] }) => {
    detect(source: CanvasImageSource): Promise<Array<{ rawValue?: string }>>;
  };
};

/**
 * Abre la cámara del navegador, dibuja el vídeo en un canvas oculto y decodifica
 * códigos QR con jsQR. Se usa en el panel de cuenta y administración para
 * autorizar el inicio de sesión de otro dispositivo sin salir de la web.
 */
@Injectable({ providedIn: 'root' })
export class QrCameraScanner {
  private stream: MediaStream | null = null;
  private frameTimer: ReturnType<typeof setTimeout> | null = null;
  private videoElement: HTMLVideoElement | null = null;
  private active = false;
  private generation = 0;

  isSupported(): boolean {
    return (
      typeof navigator !== 'undefined' &&
      typeof navigator.mediaDevices?.getUserMedia === 'function'
    );
  }

  async start(
    video: HTMLVideoElement,
    onDetected: (value: string) => void,
  ): Promise<void> {
    this.stop();
    const generation = ++this.generation;

    if (!this.isSupported()) {
      const insecure =
        typeof window !== 'undefined' &&
        window.isSecureContext === false &&
        !/^https?:$/.test(window.location.protocol);
      throw new QrCameraError(insecure ? 'insecure' : 'unsupported');
    }

    let stream: MediaStream;
    try {
      stream = await navigator.mediaDevices.getUserMedia({
        audio: false,
        video: {
          facingMode: { ideal: 'environment' },
          width: { ideal: 1280 },
          height: { ideal: 720 },
        },
      });
    } catch (error) {
      throw this.mapCameraError(error);
    }

    if (generation !== this.generation) {
      stream.getTracks().forEach((track) => track.stop());
      return;
    }

    this.stream = stream;
    this.videoElement = video;
    this.active = true;
    video.srcObject = stream;
    video.muted = true;
    video.setAttribute('playsinline', 'true');
    try {
      await video.play();
    } catch {
      // Algunos navegadores móviles exigen un gesto para reproducir; el bucle
      // de lectura sigue funcionando en cuanto el vídeo tenga fotogramas.
    }
    if (generation !== this.generation || !this.active) {
      return;
    }

    const canvas = document.createElement('canvas');
    const context = canvas.getContext('2d', { willReadFrequently: true });
    const detector = this.createNativeDetector();
    const decode = async () => {
      if (!this.active || generation !== this.generation) {
        return;
      }
      if (video.readyState >= 2 && video.videoWidth > 0 && video.videoHeight > 0) {
        let decoded: string | null = null;
        if (detector) {
          try {
            const results = await detector.detect(video);
            decoded =
              results.find(
                (item) =>
                  typeof item.rawValue === 'string' &&
                  item.rawValue.trim().length > 0,
              )?.rawValue ?? null;
          } catch {
            decoded = null;
          }
        }
        if (!decoded && context) {
          const scale = Math.min(1, 720 / Math.max(video.videoWidth, video.videoHeight));
          const width = Math.max(1, Math.round(video.videoWidth * scale));
          const height = Math.max(1, Math.round(video.videoHeight * scale));
          if (canvas.width !== width || canvas.height !== height) {
            canvas.width = width;
            canvas.height = height;
          }
          context.drawImage(video, 0, 0, width, height);
          const image = context.getImageData(0, 0, width, height);
          decoded =
            jsQR(image.data, image.width, image.height, {
              inversionAttempts: 'attemptBoth',
            })?.data ?? null;
        }
        if (decoded && decoded.trim()) {
          onDetected(decoded.trim());
        }
      }
      if (this.active && generation === this.generation) {
        this.frameTimer = setTimeout(() => {
          void decode();
        }, 180);
      }
    };
    void decode();
  }

  stop(): void {
    this.generation += 1;
    this.active = false;
    if (this.frameTimer !== null) {
      clearTimeout(this.frameTimer);
      this.frameTimer = null;
    }
    if (this.stream) {
      this.stream.getTracks().forEach((track) => track.stop());
      this.stream = null;
    }
    if (this.videoElement) {
      try {
        this.videoElement.pause();
      } catch {
        // El elemento puede haberse desconectado ya.
      }
      this.videoElement.srcObject = null;
      this.videoElement = null;
    }
  }

  private createNativeDetector(): {
    detect(source: CanvasImageSource): Promise<Array<{ rawValue?: string }>>;
  } | null {
    if (typeof window === 'undefined') {
      return null;
    }
    const Detector = (window as WindowWithBarcodeDetector).BarcodeDetector;
    if (!Detector) {
      return null;
    }
    try {
      return new Detector({ formats: ['qr_code'] });
    } catch {
      return null;
    }
  }

  private mapCameraError(error: unknown): QrCameraError {
    const name =
      error && typeof error === 'object' && 'name' in error
        ? String((error as { name?: unknown }).name ?? '')
        : '';
    switch (name) {
      case 'NotAllowedError':
      case 'PermissionDeniedError':
      case 'SecurityError':
        return new QrCameraError('permission-denied');
      case 'NotFoundError':
      case 'DevicesNotFoundError':
      case 'OverconstrainedError':
        return new QrCameraError('no-camera');
      case 'NotReadableError':
      case 'TrackStartError':
      case 'AbortError':
        return new QrCameraError('busy');
      default:
        return new QrCameraError('unknown');
    }
  }
}
