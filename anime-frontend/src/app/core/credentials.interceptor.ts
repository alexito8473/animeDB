import { HttpInterceptorFn } from '@angular/common/http';

/**
 * Las cookies de sesión son HttpOnly y same-site. En desarrollo el frontend
 * hace proxy de /api, pero con una API en otro origen también deben enviarse.
 */
export const credentialsInterceptor: HttpInterceptorFn = (request, next) =>
  next(request.clone({ withCredentials: true }));
