import { type INestApplication, ValidationPipe } from '@nestjs/common';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import type { NestExpressApplication } from '@nestjs/platform-express';
import express from 'express';
import helmet from 'helmet';
import { existsSync } from 'node:fs';
import { join, resolve } from 'node:path';
import { ApiErrorFilter } from './common/errors';
import { KvStore } from './common/kv.store';
import type { Env } from './config/env';

export function configureApp(app: INestApplication, env: Env) {
  const express = app as NestExpressApplication;
  // Behind the AWS load balancer, read the client IP from X-Forwarded-For (one hop).
  if (env.trustProxy) express.set('trust proxy', env.trustProxy);
  express.disable('x-powered-by');
  app.use(helmet());
  app.enableCors({
    origin: env.corsOrigins.length
      ? env.corsOrigins
      : env.nodeEnv !== 'production',
  });
  app.useGlobalPipes(
    new ValidationPipe({
      whitelist: true,
      forbidNonWhitelisted: true,
      transform: true,
    }),
  );
  app.useGlobalFilters(new ApiErrorFilter());
  serveAdminPanel(express, env);
  app.enableShutdownHooks();
  const kv = app.get(KvStore);
  const close = app.close.bind(app);
  app.close = async () => {
    await close();
    await kv.close();
  };
  return app;
}

/**
 * The web admin panel is a static site (admin/dist, built with Vite). When it
 * has been built, the API serves it at /admin, so one address works for the
 * API and the panel. It can also be hosted separately (S3 + CloudFront).
 */
function serveAdminPanel(app: NestExpressApplication, env: Env) {
  const dir = resolve(
    env.adminWebDir ?? join(__dirname, '..', '..', 'admin', 'dist'),
  );
  if (!existsSync(join(dir, 'index.html'))) return;
  app.use(
    (
      req: express.Request,
      res: express.Response,
      next: express.NextFunction,
    ) => {
      if (req.path === '/admin') return res.redirect(301, '/admin/');
      next();
    },
  );
  app.use(
    '/admin',
    (
      _req: express.Request,
      res: express.Response,
      next: express.NextFunction,
    ) => {
      res.setHeader('X-Frame-Options', 'DENY');
      res.setHeader('Cache-Control', 'no-cache');
      next();
    },
    express.static(dir, { index: 'index.html', fallthrough: true }),
  );
}

export function openApiDocument(app: INestApplication) {
  const config = new DocumentBuilder()
    .setTitle('Cyber Potter API')
    .setDescription(
      'App API (/v1). Errors are always { "error": { "code", "message" } } with a plain-language message the app can show.',
    )
    .setVersion('0.1.0')
    .addBearerAuth()
    .build();
  return SwaggerModule.createDocument(app, config);
}
