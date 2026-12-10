import { Logger } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module';
import { loadEnv } from './config/env';
import { configureApp, openApiDocument } from './setup-app';

async function bootstrap() {
  // Local development reads .env; deployed environments set real variables.
  try {
    process.loadEnvFile();
  } catch {
    // No .env file.
  }
  const env = loadEnv();
  const app = configureApp(
    await NestFactory.create(AppModule.register(env)),
    env,
  );
  if (env.nodeEnv !== 'production')
    SwaggerModule.setup('docs', app, openApiDocument(app));
  await app.listen(env.port, '0.0.0.0');

  const log = new Logger('Server');
  log.log(
    `Cyber Potter API on http://localhost:${env.port}${env.nodeEnv !== 'production' ? ' (docs at /docs)' : ''}`,
  );
  if (env.smsProvider === 'console')
    log.warn('SMS_PROVIDER=console: codes are logged here, not sent.');
  if (!env.redisUrl)
    log.warn(
      'No REDIS_URL: using in-memory store (one process only, cleared on restart).',
    );
  if (!env.googlePlacesApiKey)
    log.warn(
      'No GOOGLE_PLACES_API_KEY: institute suggestions use the demo list.',
    );
}

void bootstrap();
