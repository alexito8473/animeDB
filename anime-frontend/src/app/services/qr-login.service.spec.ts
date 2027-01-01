import { provideHttpClient } from '@angular/common/http';
import { HttpTestingController, provideHttpClientTesting } from '@angular/common/http/testing';
import { TestBed } from '@angular/core/testing';
import { provideRouter } from '@angular/router';

import { AccountSession } from '../models/account.model';
import { AdminSession } from '../models/admin.model';
import { QrLoginStartResponse } from '../models/qr-login.model';
import { AccountService } from './account.service';
import { AuthService } from './auth.service';

const ACCOUNT_SESSION: AccountSession = {
  id: 12,
  email: 'user@example.com',
  name: 'Usuario',
  mustChangePassword: false,
  createdAt: '2027-01-01T00:00:00Z',
  lastLoginAt: null,
};

const ADMIN_SESSION: AdminSession = {
  id: 3,
  username: 'admin',
  displayName: 'Administrador',
  email: 'admin@example.com',
  roleCode: 'SUPER_ADMIN',
  roleName: 'Superadministrador',
  roleLevel: 100,
  mustChangePassword: false,
  lastLoginAt: null,
  permissions: ['admin.read'],
};

function startTicket(type: 'account' | 'admin'): QrLoginStartResponse {
  return {
    ticket: 'ticket-1',
    claimToken: 'claim-1',
    qrData: `animedb://auth/qr?type=${type}&code=${'b'.repeat(64)}`,
    expiresAt: '2027-01-01T12:02:00Z',
    pollIntervalMillis: 1500,
  };
}

describe('Inicio de sesión por QR en servicios web', () => {
  let httpMock: HttpTestingController;
  let account: AccountService;
  let auth: AuthService;

  beforeEach(() => {
    TestBed.configureTestingModule({
      providers: [
        provideRouter([]),
        provideHttpClient(),
        provideHttpClientTesting(),
      ],
    });
    httpMock = TestBed.inject(HttpTestingController);
    account = TestBed.inject(AccountService);
    auth = TestBed.inject(AuthService);
  });

  afterEach(() => {
    httpMock.verify();
  });

  it('solicita el token CSRF antes de crear el ticket QR de cuenta y guarda la sesión al confirmarse', () => {
    let ticket: QrLoginStartResponse | undefined;
    account.startQrLogin(false).subscribe((value) => (ticket = value));

    httpMock.expectOne('/api/auth/csrf').flush(null);
    const start = httpMock.expectOne('/api/account/auth/qr/start');
    expect(start.request.method).toBe('POST');
    expect(start.request.body).toEqual({ rememberMe: false });
    start.flush(startTicket('account'));
    expect(ticket?.ticket).toBe('ticket-1');

    let status = '';
    account
      .pollQrLogin({ ticket: 'ticket-1', claimToken: 'claim-1' })
      .subscribe((response) => (status = response.status));

    const poll = httpMock.expectOne('/api/account/auth/qr/poll');
    expect(poll.request.method).toBe('POST');
    expect(poll.request.body).toEqual({ ticket: 'ticket-1', claimToken: 'claim-1' });
    poll.flush({ status: 'CONFIRMED', session: ACCOUNT_SESSION });

    expect(status).toBe('CONFIRMED');
    expect(account.session()).toEqual(ACCOUNT_SESSION);
  });

  it('envía la autorización QR de cuenta y administración con el token CSRF', () => {
    const qr = `animedb://auth/qr?type=account&code=${'c'.repeat(64)}`;
    account.approveQrLogin(`  ${qr}  `).subscribe();
    const accountCsrf = httpMock.expectOne('/api/auth/csrf');
    expect(accountCsrf.request.method).toBe('GET');
    accountCsrf.flush(null);
    const accountApprove = httpMock.expectOne('/api/account/auth/qr/approve');
    expect(accountApprove.request.method).toBe('POST');
    expect(accountApprove.request.body).toEqual({ qr });
    accountApprove.flush({ status: 'CONFIRMED' });

    const adminQr = `animedb://auth/qr?type=admin&code=${'d'.repeat(64)}`;
    auth.approveQrLogin(adminQr).subscribe();
    const adminCsrf = httpMock.expectOne('/api/auth/csrf');
    expect(adminCsrf.request.method).toBe('GET');
    adminCsrf.flush(null);
    const adminApprove = httpMock.expectOne('/api/auth/qr/approve');
    expect(adminApprove.request.method).toBe('POST');
    expect(adminApprove.request.body).toEqual({ qr: adminQr });
    adminApprove.flush({ status: 'CONFIRMED' });
  });

  it('solicita el token CSRF antes de crear el ticket QR de administración y guarda la sesión al confirmarse', () => {
    let ticket: QrLoginStartResponse | undefined;
    auth.startQrLogin(true).subscribe((value) => (ticket = value));

    httpMock.expectOne('/api/auth/csrf').flush(null);
    const start = httpMock.expectOne('/api/auth/qr/start');
    expect(start.request.method).toBe('POST');
    expect(start.request.body).toEqual({ rememberMe: true });
    start.flush(startTicket('admin'));
    expect(ticket?.qrData).toContain('type=admin');

    let status = '';
    auth
      .pollQrLogin({ ticket: 'ticket-1', claimToken: 'claim-1' })
      .subscribe((response) => (status = response.status));

    const poll = httpMock.expectOne('/api/auth/qr/poll');
    expect(poll.request.method).toBe('POST');
    poll.flush({ status: 'CONFIRMED', session: ADMIN_SESSION });

    expect(status).toBe('CONFIRMED');
    expect(auth.session()).toEqual(ADMIN_SESSION);
  });
});
