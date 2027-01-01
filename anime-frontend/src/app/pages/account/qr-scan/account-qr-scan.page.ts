import { Component, inject } from '@angular/core';
import { RouterLink } from '@angular/router';

import { QrLoginScanner } from '../../../components/qr-login-scanner/qr-login-scanner';
import { AccountService } from '../../../services/account.service';

@Component({
  imports: [QrLoginScanner, RouterLink],
  selector: 'app-account-qr-scan',
  styleUrl: './account-qr-scan.page.scss',
  templateUrl: './account-qr-scan.page.html',
})
export class AccountQrScanPage {
  private readonly account = inject(AccountService);

  readonly approveRequest = (qr: string) => this.account.approveQrLogin(qr);
}
