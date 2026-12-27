import { TestBed } from '@angular/core/testing';

import { ToastService } from './toast.service';

describe('ToastService', () => {
  let service: ToastService;

  beforeEach(() => {
    vi.useFakeTimers();
    TestBed.configureTestingModule({});
    service = TestBed.inject(ToastService);
  });

  afterEach(() => {
    vi.useRealTimers();
  });

  it('ignora mensajes vacíos y recorta espacios', () => {
    expect(service.show('   ')).toBe(0);
    expect(service.toasts()).toEqual([]);

    const id = service.show('  Guardado  ', 'success', 0);
    expect(id).toBeGreaterThan(0);
    expect(service.toasts()).toEqual([{ id, message: 'Guardado', kind: 'success' }]);
  });

  it('evita duplicados con el mismo texto y tipo', () => {
    const first = service.info('Sesión iniciada', 0);
    const second = service.info('Sesión iniciada', 0);

    expect(second).toBe(first);
    expect(service.toasts()).toHaveLength(1);
  });

  it('limita los avisos visibles a cuatro y permite descartarlos', () => {
    const ids = [1, 2, 3, 4, 5].map((n) => service.show(`Aviso ${n}`, 'info', 0));
    expect(service.toasts()).toHaveLength(4);
    expect(service.toasts().map((toast) => toast.message)).toEqual([
      'Aviso 2',
      'Aviso 3',
      'Aviso 4',
      'Aviso 5',
    ]);

    service.dismiss(ids[2]);
    expect(service.toasts().some((toast) => toast.id === ids[2])).toBe(false);

    service.clear();
    expect(service.toasts()).toEqual([]);
  });

  it('descarta automáticamente los avisos temporales', () => {
    service.error('Fallo de red', 1000);
    expect(service.toasts()).toHaveLength(1);

    vi.advanceTimersByTime(999);
    expect(service.toasts()).toHaveLength(1);

    vi.advanceTimersByTime(1);
    expect(service.toasts()).toEqual([]);
  });
});
