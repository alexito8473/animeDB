import {
  AngularNodeAppEngine,
  createNodeRequestHandler,
  isMainModule,
  writeResponseToNodeResponse,
} from '@angular/ssr/node';
import express from 'express';
import { Agent as HttpAgent, request as httpRequest } from 'node:http';
import type { ClientRequest, IncomingHttpHeaders, IncomingMessage } from 'node:http';
import { Agent as HttpsAgent, request as httpsRequest } from 'node:https';
import { join } from 'node:path';

const browserDistFolder = join(import.meta.dirname, '../browser');

const app = express();
const angularApp = new AngularNodeAppEngine();

// Solo confía en X-Forwarded-For si el frontend está detrás de un proxy de confianza
// (Cloudflare Tunnel, Tailscale, nginx...). Por defecto se usa la IP del socket.
app.set('trust proxy', process.env['TRUST_PROXY'] === 'true' ? 1 : false);

const apiProxyTarget = new URL(
  process.env['API_PROXY_TARGET'] || 'http://localhost:8080',
);

/**
 * Conexiones reutilizables y acotadas hacia la API. El límite evita que un
 * fallo de cancelación agote descriptores o memoria; si se supera, las
 * peticiones esperan en cola en vez de abrir sockets sin control.
 */
const proxyMaxSockets = positiveInt(
  process.env['API_PROXY_MAX_SOCKETS'],
  64,
);

const httpAgent = new HttpAgent({
  keepAlive: true,
  keepAliveMsecs: 15_000,
  maxSockets: proxyMaxSockets,
  maxFreeSockets: Math.min(proxyMaxSockets, 16),
  scheduling: 'lifo',
});

const httpsAgent = new HttpsAgent({
  keepAlive: true,
  keepAliveMsecs: 15_000,
  maxSockets: proxyMaxSockets,
  maxFreeSockets: Math.min(proxyMaxSockets, 16),
  scheduling: 'lifo',
});

// Cabeceras de salto a salto: no deben reenviarse entre dos conexiones HTTP.
const HOP_BY_HOP_HEADERS = new Set([
  'connection',
  'keep-alive',
  'proxy-authenticate',
  'proxy-authorization',
  'te',
  'trailer',
  'trailers',
  'transfer-encoding',
  'upgrade',
]);

function positiveInt(value: string | undefined, fallback: number): number {
  const parsed = Number.parseInt(value ?? '', 10);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

function forwardableHeaders(
  headers: IncomingHttpHeaders,
): Record<string, string | string[]> {
  const result: Record<string, string | string[]> = {};

  for (const [name, value] of Object.entries(headers)) {
    const lower = name.toLowerCase();
    if (value === undefined || HOP_BY_HOP_HEADERS.has(lower)) {
      continue;
    }
    result[lower] = value;
  }

  return result;
}

/**
 * Proxy same-origin /api requests to the Spring Boot backend.
 *
 * En producción el gateway (Caddy) envía /api directamente al backend y este
 * proxy no se usa para el catálogo ni para el vídeo. Se mantiene como respaldo
 * para desarrollo y para acceder al contenedor frontend sin gateway.
 *
 * La parte crítica es cancelar el socket ascendente cuando el navegador corta
 * una petición Range (al mover la barra de progreso): sin esto, cada salto deja
 * una conexión viva leyendo el vídeo y acumula sockets y memoria en Node.
 */
app.use('/api', (req, res) => {
  const target = new URL(req.originalUrl, apiProxyTarget);
  const secure = target.protocol === 'https:';
  const requestFn = secure ? httpsRequest : httpRequest;
  const forwardedHeaders = forwardableHeaders(req.headers);
  forwardedHeaders['host'] = target.host;
  // El navegador habla same-origin con este proxy. Si reenviásemos su Origin,
  // Spring vería una petición cruzada y CORS la rechazaría al acceder por LAN
  // o Tailscale. El proxy es el único cliente del backend, así que se elimina.
  delete forwardedHeaders['origin'];
  const clientIp = req.ip || req.socket.remoteAddress;
  if (clientIp) {
    // El backend solo ve esta cabecera: no reenviamos la que envíe el cliente.
    forwardedHeaders['x-forwarded-for'] = clientIp;
    forwardedHeaders['x-real-ip'] = clientIp;
  } else {
    delete forwardedHeaders['x-forwarded-for'];
    delete forwardedHeaders['x-real-ip'];
  }

  let proxyRequest: ClientRequest | undefined;
  let proxyResponse: IncomingMessage | undefined;
  let closed = false;

  const closeUpstream = () => {
    if (closed) {
      return;
    }
    closed = true;
    proxyResponse?.destroy();
    if (proxyRequest && !proxyRequest.destroyed) {
      proxyRequest.destroy();
    }
  };

  proxyRequest = requestFn(
    {
      protocol: target.protocol,
      hostname: target.hostname,
      port: target.port || (target.protocol === 'https:' ? 443 : 80),
      path: `${target.pathname}${target.search}`,
      method: req.method,
      headers: forwardedHeaders,
      agent: secure ? httpsAgent : httpAgent,
    },
    (upstream) => {
      proxyResponse = upstream;
      res.writeHead(upstream.statusCode ?? 502, forwardableHeaders(upstream.headers));
      upstream.pipe(res);

      upstream.on('error', () => {
        closeUpstream();
        if (!res.destroyed) {
          res.destroy();
        }
      });
      upstream.on('aborted', () => {
        closeUpstream();
        if (!res.destroyed) {
          res.destroy();
        }
      });
    },
  );

  proxyRequest.on('error', (error) => {
    if (closed) {
      return;
    }
    closed = true;
    console.error('API proxy error:', error);
    if (!res.headersSent) {
      res.status(502).json({ error: 'Bad Gateway' });
    } else if (!res.destroyed) {
      res.destroy();
    }
  });

  res.on('finish', () => {
    closed = true;
  });
  res.on('close', () => {
    if (!res.writableEnded) {
      closeUpstream();
    }
  });
  req.on('aborted', closeUpstream);
  req.on('error', closeUpstream);

  if (req.method === 'GET' || req.method === 'HEAD') {
    proxyRequest.end();
  } else {
    req.pipe(proxyRequest);
  }
});

/**
 * Serve static files from /browser
 */
app.use(
  express.static(browserDistFolder, {
    maxAge: '1y',
    index: false,
    redirect: false,
  }),
);

/**
 * Handle all other requests by rendering the Angular application.
 */
app.use((req, res, next) => {
  angularApp
    .handle(req)
    .then((response) =>
      response ? writeResponseToNodeResponse(response, res) : next(),
    )
    .catch(next);
});

/**
 * Start the server if this module is the main entry point, or it is ran via PM2.
 * The server listens on the port defined by the `PORT` environment variable, or defaults to 4000.
 */
if (isMainModule(import.meta.url) || process.env['pm_id']) {
  const port = process.env['PORT'] || 4000;
  app.listen(port, (error) => {
    if (error) {
      throw error;
    }

    console.log(`Node Express server listening on http://localhost:${port}`);
  });
}

/**
 * Request handler used by the Angular CLI (for dev-server and during build) or Firebase Cloud Functions.
 */
export const reqHandler = createNodeRequestHandler(app);
