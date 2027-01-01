import { Component, inject } from '@angular/core';
import { RouterLink } from '@angular/router';

import { QrLoginScanner } from '../../../components/qr-login-scanner/qr-login-scanner';
import { AuthService } from '../../../services/auth.service';

@Component({
  imports: [QrLoginScanner, RouterLink],
  selector: 'app-admin-qr-scan',
  styleUrl: './admin-qr-scan.page.scss',
  templateUrl: './admin-qr-scan.page.html',
})
export class AdminQrScanPage {
  private readonly auth = inject(AuthService);

  readonly approveRequest = (qr: string) => this.auth.approveQrLogin(qr);
}
