import { HttpErrorResponse } from '@angular/common/http';
import { ComponentFixture, TestBed } from '@angular/core/testing';
import { of, Subject, throwError } from 'rxjs';

import {
  QrLoginPollRequest,
  QrLoginPollResponse,
  QrLoginStartResponse,
} from '../../models/qr-login.model';
import { QrLoginPanel } from './qr-login-panel';

function ticket(overrides: Partial<QrLoginStartResponse> = {}): QrLoginStartResponse {
  return {
    ticket: 'ticket-1',
    claimToken: 'claim-1',
    qrData: 'animedb://auth/qr?type=account&code=' + 'a'.repeat(64),
    expiresAt: new Date(Date.now() + 120_000).toISOString(),
    pollIntervalMillis: 1500,
    ...overrides,
  };
}

async function settle(fixture: ComponentFixture<QrLoginPanel>): Promise<void> {
  await Promise.resolve();
  await Promise.resolve();
  fixture.detectChanges();
}

describe('QrLoginPanel', () => {
  let fixture: ComponentFixture<QrLoginPanel>;
  let start: ReturnType<typeof vi.fn>;
  let poll: ReturnType<typeof vi.fn>;

  function createPanel(options: {
    kind?: 'account' | 'admin';
    initialRememberMe?: boolean;
    startImpl?: () => unknown;
    pollImpl?: (request: QrLoginPollRequest) => unknown;
  } = {}): void {
    start = vi.fn(() => of(ticket()) as unknown);
    poll = vi.fn((request: QrLoginPollRequest) => {
      void request;
      return of<QrLoginPollResponse<unknown>>({ status: 'PENDING' });
    });
    if (options.startImpl) {
      start.mockImplementation(options.startImpl);
    }
    if (options.pollImpl) {
      poll.mockImplementation(options.pollImpl);
    }

    fixture = TestBed.createComponent(QrLoginPanel);
    fixture.componentRef.setInput('kind', options.kind ?? 'account');
    fixture.componentRef.setInput('initialRememberMe', options.initialRememberMe ?? true);
    fixture.componentRef.setInput('startRequest', start);
    fixture.componentRef.setInput('pollRequest', poll);
    fixture.detectChanges();
  }

  beforeEach(() => {
    vi.useFakeTimers();
    vi.setSystemTime(new Date('2027-01-01T12:00:00.000Z'));
    TestBed.configureTestingModule({ imports: [QrLoginPanel] });
  });

  afterEach(() => {
    fixture?.destroy();
    vi.useRealTimers();
  });

  it('genera y muestra el QR, cuenta atrás y consulta el estado periódicamente', async () => {
    createPanel();
    await settle(fixture);

    const element = fixture.nativeElement as HTMLElement;
    const frame = element.querySelector('.qr-frame');
    expect(start).toHaveBeenCalledWith(true);
    expect(frame?.querySelector('svg')).toBeTruthy();
    expect(element.textContent).toContain('Caduca en 2:00');
    expect(element.textContent).toContain('pestaña Cuenta');

    expect(poll).not.toHaveBeenCalled();
    vi.advanceTimersByTime(1500);
    expect(poll).toHaveBeenCalledTimes(1);
    expect(poll).toHaveBeenCalledWith({ ticket: 'ticket-1', claimToken: 'claim-1' });

    vi.advanceTimersByTime(1500);
    expect(poll).toHaveBeenCalledTimes(2);

    vi.advanceTimersByTime(1000);
    fixture.detectChanges();
    expect(element.textContent).toContain('Caduca en 1:56');
  });

  it('emite confirmed y deja de consultar cuando el backend confirma la sesión', async () => {
    const confirmed = vi.fn();
    createPanel({
      pollImpl: () =>
        of<QrLoginPollResponse<unknown>>({
          status: 'CONFIRMED',
          session: { id: 7, email: 'user@example.com' },
        }),
    });
    fixture.componentInstance.confirmed.subscribe(confirmed);
    await settle(fixture);

    vi.advanceTimersByTime(1500);
    expect(confirmed).toHaveBeenCalledTimes(1);

    vi.advanceTimersByTime(5000);
    expect(poll).toHaveBeenCalledTimes(1);
  });

  it('muestra error si el backend confirma sin sesión y permite reintentar', async () => {
    let calls = 0;
    createPanel({
      startImpl: () => {
        calls += 1;
        return calls === 1
          ? of(ticket())
          : of(ticket({ ticket: 'ticket-2', claimToken: 'claim-2' }));
      },
      pollImpl: () => of<QrLoginPollResponse<unknown>>({ status: 'CONFIRMED', session: null }),
    });
    await settle(fixture);

    vi.advanceTimersByTime(1500);
    fixture.detectChanges();
    const element = fixture.nativeElement as HTMLElement;
    expect(element.textContent).toContain('no devolvió la sesión');

    const retry = element.querySelector<HTMLButtonElement>('.qr-primary');
    expect(retry).toBeTruthy();
    retry?.click();
    await settle(fixture);
    expect(start).toHaveBeenCalledTimes(2);
    expect(element.querySelector('.qr-frame svg')).toBeTruthy();
  });

  it('marca el QR como caducado al agotarse el tiempo y permite generar otro', async () => {
    createPanel({
      startImpl: () => of(ticket({ expiresAt: new Date(Date.now() + 3000).toISOString() })),
    });
    await settle(fixture);
    const element = fixture.nativeElement as HTMLElement;

    vi.advanceTimersByTime(3000);
    fixture.detectChanges();
    expect(element.textContent).toContain('El código QR ha caducado');
    expect(element.querySelector('.qr-frame')).toBeNull();

    const callsAtExpiry = poll.mock.calls.length;
    vi.advanceTimersByTime(3000);
    expect(poll).toHaveBeenCalledTimes(callsAtExpiry);

    element.querySelector<HTMLButtonElement>('.qr-primary')?.click();
    await settle(fixture);
    expect(start).toHaveBeenCalledTimes(2);
    expect(element.querySelector('.qr-frame svg')).toBeTruthy();
  });

  it('marca el QR como caducado cuando el backend responde EXPIRED', async () => {
    createPanel({
      pollImpl: () => of<QrLoginPollResponse<unknown>>({ status: 'EXPIRED' }),
    });
    await settle(fixture);

    vi.advanceTimersByTime(1500);
    fixture.detectChanges();
    const element = fixture.nativeElement as HTMLElement;
    expect(element.textContent).toContain('El código QR ha caducado');
    expect(element.querySelector('.qr-frame')).toBeNull();
  });

  it('muestra el mensaje del servidor si falla el inicio y regenera al pulsar', async () => {
    let calls = 0;
    createPanel({
      startImpl: () => {
        calls += 1;
        if (calls === 1) {
          return throwError(
            () =>
              new HttpErrorResponse({
                status: 429,
                error: { message: 'Demasiados intentos. Espera un momento.' },
                url: '/api/account/auth/qr/start',
              }),
          );
        }
        return of(ticket());
      },
    });
    await settle(fixture);
    const element = fixture.nativeElement as HTMLElement;
    expect(element.textContent).toContain('Demasiados intentos. Espera un momento.');

    element.querySelector<HTMLButtonElement>('.qr-primary')?.click();
    await settle(fixture);
    expect(element.querySelector('.qr-frame svg')).toBeTruthy();
  });

  it('regenera el ticket al cambiar «mantener sesión» y emite usePassword', async () => {
    createPanel({ initialRememberMe: false });
    await settle(fixture);
    expect(start).toHaveBeenLastCalledWith(false);

    const element = fixture.nativeElement as HTMLElement;
    const checkbox = element.querySelector<HTMLInputElement>('.qr-check input');
    expect(checkbox?.checked).toBe(false);
    checkbox!.checked = true;
    checkbox!.dispatchEvent(new Event('change'));
    await settle(fixture);
    expect(start).toHaveBeenLastCalledWith(true);
    expect(start).toHaveBeenCalledTimes(2);

    const usePassword = vi.fn();
    fixture.componentInstance.usePassword.subscribe(usePassword);
    element.querySelector<HTMLButtonElement>('.qr-switch')?.click();
    expect(usePassword).toHaveBeenCalledTimes(1);
  });

  it('usa instrucciones de administración en modo admin', async () => {
    createPanel({ kind: 'admin' });
    await settle(fixture);
    const element = fixture.nativeElement as HTMLElement;
    expect(element.textContent).toContain('pestaña Administración');
    expect(element.textContent).toContain('Usar usuario y contraseña');
  });

  it('cancela el polling si se destruye el panel', async () => {
    const pending = new Subject<QrLoginPollResponse<unknown>>();
    createPanel({ pollImpl: () => pending });
    await settle(fixture);

    vi.advanceTimersByTime(1500);
    expect(poll).toHaveBeenCalledTimes(1);
    fixture.destroy();
    pending.complete();

    vi.advanceTimersByTime(10_000);
    expect(poll).toHaveBeenCalledTimes(1);
  });
});
