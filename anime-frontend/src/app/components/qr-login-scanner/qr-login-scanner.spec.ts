import { HttpErrorResponse } from '@angular/common/http';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';
import { of, throwError } from 'rxjs';

import { QrLoginKind } from '../../models/qr-login.model';
import {
  QrCameraError,
  QrCameraScanner,
} from '../../services/qr-camera-scanner.service';
import { QrLoginScanner } from './qr-login-scanner';

const ACCOUNT_QR = 'animedb://auth/qr?type=account&code=' + 'a'.repeat(64);
const OTHER_ACCOUNT_QR = 'animedb://auth/qr?type=account&code=' + 'c'.repeat(64);
const ADMIN_QR = 'animedb://auth/qr?type=admin&code=' + 'b'.repeat(64);

class FakeQrCameraScanner {
  startImpl: () => Promise<void> = async () => undefined;
  detect: ((value: string) => void) | null = null;
  readonly start = vi.fn(
    async (_video: HTMLVideoElement, onDetected: (value: string) => void) => {
      this.detect = onDetected;
      await this.startImpl();
    },
  );
  readonly stop = vi.fn();

  emit(value: string): void {
    this.detect?.(value);
  }
}

async function settle(): Promise<void> {
  await Promise.resolve();
  await Promise.resolve();
}

describe('QrLoginScanner', () => {
  let fixture: ComponentFixture<QrLoginScanner>;
  let camera: FakeQrCameraScanner;
  let approve: ReturnType<typeof vi.fn>;

  beforeEach(() => {
    camera = new FakeQrCameraScanner();
    approve = vi.fn(() => of({ status: 'CONFIRMED' }));
    TestBed.configureTestingModule({
      imports: [QrLoginScanner],
      providers: [
        provideRouter([]),
        { provide: QrCameraScanner, useValue: camera },
      ],
    });
  });

  afterEach(() => {
    fixture?.destroy();
    vi.restoreAllMocks();
  });

  function createScanner(
    kind: QrLoginKind = 'account',
    startImpl?: () => Promise<void>,
  ): HTMLElement {
    if (startImpl) {
      camera.startImpl = startImpl;
    }
    fixture = TestBed.createComponent(QrLoginScanner);
    fixture.componentRef.setInput('kind', kind);
    fixture.componentRef.setInput('approveRequest', approve);
    fixture.componentRef.setInput('backLink', kind === 'account' ? '/cuenta' : '/admin');
    fixture.detectChanges();
    return fixture.nativeElement as HTMLElement;
  }

  async function flush(): Promise<void> {
    await settle();
    fixture.detectChanges();
  }

  it('activa la cámara al abrirse y confirma antes de autorizar', async () => {
    const element = createScanner();
    await flush();

    expect(camera.start).toHaveBeenCalledTimes(1);
    expect(element.querySelector('.qr-camera-video.active')).toBeTruthy();

    camera.emit(ACCOUNT_QR);
    fixture.detectChanges();
    expect(element.textContent).toContain('¿Autorizar inicio de sesión?');
    expect(element.textContent).toContain('tu cuenta de AnimeDB');
    expect(approve).not.toHaveBeenCalled();

    element.querySelector<HTMLButtonElement>('.qr-confirm .qr-primary')?.click();
    await flush();

    expect(approve).toHaveBeenCalledWith(ACCOUNT_QR);
    expect(element.textContent).toContain('Inicio de sesión autorizado');
    expect(camera.stop).toHaveBeenCalled();
  });

  it('rechaza un QR de administración en el escáner de cuenta', async () => {
    const element = createScanner('account');
    await flush();

    camera.emit(ADMIN_QR);
    fixture.detectChanges();

    expect(element.textContent).toContain('acceso de administración');
    expect(element.querySelector('.qr-confirm')).toBeNull();
    expect(approve).not.toHaveBeenCalled();
  });

  it('rechaza códigos dañados y permite cancelar la confirmación', async () => {
    const element = createScanner('account');
    await flush();

    camera.emit('https://example.com/no-es-animedb');
    fixture.detectChanges();
    expect(element.textContent).toContain('no pertenece a AnimeDB');
    expect(element.querySelector('.qr-confirm')).toBeNull();

    camera.emit(ACCOUNT_QR);
    fixture.detectChanges();
    element.querySelector<HTMLButtonElement>('.qr-confirm .qr-secondary')?.click();
    fixture.detectChanges();
    expect(element.querySelector('.qr-confirm')).toBeNull();
    expect(approve).not.toHaveBeenCalled();

    // El mismo QR no reabre la confirmación mientras siga delante de la cámara.
    camera.emit(ACCOUNT_QR);
    fixture.detectChanges();
    expect(element.querySelector('.qr-confirm')).toBeNull();

    // Un QR distinto sí vuelve a pedir confirmación.
    camera.emit(OTHER_ACCOUNT_QR);
    fixture.detectChanges();
    expect(element.querySelector('.qr-confirm')).toBeTruthy();
  });

  it('muestra el error de permiso y permite reintentar la cámara', async () => {
    const element = createScanner('admin', async () => {
      throw new QrCameraError('permission-denied');
    });
    await flush();

    expect(element.textContent).toContain('Permiso de cámara denegado');
    const retry = element.querySelector<HTMLButtonElement>(
      '.qr-scanner > .qr-primary',
    );
    expect(retry?.textContent).toContain('Activar cámara');

    camera.startImpl = async () => undefined;
    retry?.click();
    await flush();
    expect(camera.start).toHaveBeenCalledTimes(2);
    expect(element.textContent).not.toContain('Permiso de cámara denegado');

    camera.emit(ADMIN_QR);
    fixture.detectChanges();
    expect(element.textContent).toContain('sesión de administración');
    expect(element.textContent).toContain('¿Autorizar inicio de sesión?');
  });

  it('muestra el error del servidor al autorizar y deja reintentar', async () => {
    const element = createScanner();
    approve.mockImplementation(() =>
      throwError(
        () =>
          new HttpErrorResponse({
            status: 400,
            error: { message: 'El código QR ha caducado. Genera uno nuevo.' },
            url: '/api/account/auth/qr/approve',
          }),
      ),
    );
    await flush();

    camera.emit(ACCOUNT_QR);
    fixture.detectChanges();
    element.querySelector<HTMLButtonElement>('.qr-confirm .qr-primary')?.click();
    await flush();

    expect(element.textContent).toContain(
      'El código QR ha caducado. Genera uno nuevo.',
    );
    expect(element.querySelector('.qr-confirm')).toBeNull();
    expect(element.textContent).not.toContain('Inicio de sesión autorizado');

    approve.mockReturnValue(of({ status: 'CONFIRMED' }));
    camera.emit(OTHER_ACCOUNT_QR);
    fixture.detectChanges();
    element.querySelector<HTMLButtonElement>('.qr-confirm .qr-primary')?.click();
    await flush();
    expect(approve).toHaveBeenLastCalledWith(OTHER_ACCOUNT_QR);
    expect(element.textContent).toContain('Inicio de sesión autorizado');
  });
});
