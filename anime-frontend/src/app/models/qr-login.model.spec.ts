import { validateQrLoginPayload } from './qr-login.model';

const CODE = 'a'.repeat(64);

describe('validateQrLoginPayload', () => {
  it('acepta el payload de cuenta y normaliza el código', () => {
    const result = validateQrLoginPayload(
      `  animedb://auth/qr?type=account&code=${CODE.toUpperCase()}  `,
      'account',
    );

    expect(result.valid).toBe(true);
    expect(result.code).toBe(CODE);
    expect(result.raw).toContain('animedb://auth/qr?type=account');
    expect(result.error).toBeNull();
  });

  it('acepta un código hexadecimal directo y el payload de administración', () => {
    expect(validateQrLoginPayload(CODE, 'admin')).toMatchObject({
      valid: true,
      code: CODE,
    });
    expect(
      validateQrLoginPayload(
        `animedb://auth/qr?type=admin&code=${CODE}`,
        'admin',
      ).valid,
    ).toBe(true);
  });

  it('rechaza códigos cruzados entre cuenta y administración', () => {
    const accountInAdmin = validateQrLoginPayload(
      `animedb://auth/qr?type=account&code=${CODE}`,
      'admin',
    );
    const adminInAccount = validateQrLoginPayload(
      `animedb://auth/qr?type=admin&code=${CODE}`,
      'account',
    );

    expect(accountInAdmin.valid).toBe(false);
    expect(accountInAdmin.error).toContain('cuenta de usuario');
    expect(adminInAccount.valid).toBe(false);
    expect(adminInAccount.error).toContain('administración');
  });

  it('rechaza códigos vacíos, esquemas ajenos y códigos mal formados', () => {
    for (const input of [
      '   ',
      'https://example.com/qr',
      `animedb://other/qr?type=account&code=${CODE}`,
      'animedb://auth/other?type=account&code=' + CODE,
      'animedb://auth/qr?type=account&code=1234',
      'animedb://auth/qr?type=other&code=' + CODE,
    ]) {
      const result = validateQrLoginPayload(input, 'account');
      expect(result.valid, input).toBe(false);
      expect(result.error, input).toBeTruthy();
    }
  });

  it('rechaza un payload con esquema de otra aplicación', () => {
    const result = validateQrLoginPayload(
      `otraapp://auth/qr?type=account&code=${CODE}`,
      'account',
    );
    expect(result.valid).toBe(false);
    expect(result.error).toContain('no pertenece a AnimeDB');
  });
});
