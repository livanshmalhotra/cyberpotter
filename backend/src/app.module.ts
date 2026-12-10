import { DynamicModule, Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { AuthGuard } from './common/auth.guard';
import { Clock, SystemClock } from './common/clock';
import { CryptoService } from './common/crypto.service';
import { KvStore, MemoryKvStore, RedisKvStore } from './common/kv.store';
import { PrismaService } from './common/prisma.service';
import { RateLimiter } from './common/rate-limiter';
import { ENV, type Env } from './config/env';
import { AuthController } from './modules/auth/auth.controller';
import { AuthService } from './modules/auth/auth.service';
import { OtpService } from './modules/auth/otp.service';
import { SessionsService } from './modules/auth/sessions.service';
import { DevicesController } from './modules/devices/devices.controller';
import { HealthController } from './modules/health/health.controller';
import { InstitutesController } from './modules/institutes/institutes.controller';
import { InstitutesService } from './modules/institutes/institutes.service';
import {
  DemoPlacesProvider,
  GooglePlacesProvider,
  PlacesProvider,
} from './modules/institutes/places.provider';
import {
  ConsoleSmsSender,
  Msg91SmsSender,
  SmsSender,
} from './modules/sms/sms.service';
import {
  GuardianConsentController,
  GuardianConsentService,
} from './modules/users/guardian-consent';
import { UsersController } from './modules/users/users.controller';
import { UsersService } from './modules/users/users.service';
import { AdminGuard } from './modules/admin/admin.guard';
import { AdminAuthController } from './modules/admin/admin-auth.controller';
import { AdminAuthService } from './modules/admin/admin-auth.service';
import {
  AdminController,
  AdminsController,
  AdminUsersController,
} from './modules/admin/admin.controller';
import { AdminUsersService } from './modules/admin/admin-users.service';
import { AdminsService } from './modules/admin/admins.service';
import { AnalyticsService } from './modules/admin/analytics.service';
import { AuditService } from './modules/admin/audit.service';
import {
  AdminContentController,
  ContentController,
} from './modules/content/content.controller';
import { ContentService } from './modules/content/content.service';
import { EventsController } from './modules/events/events.controller';

/**
 * Sprint 1: sign-in, sessions, devices, profile, institutes and guardian
 * consent. Sprint 2: content, usage events, and the admin API (staff sign-in
 * with 2-step verification, roles, audit log, analytics, users, staff).
 * Expert requests and notifications come next.
 */
@Module({})
export class AppModule {
  static register(env: Env): DynamicModule {
    return {
      module: AppModule,
      imports: [
        JwtModule.register({
          secret: env.jwtSecret,
          signOptions: { algorithm: 'HS256' },
        }),
      ],
      controllers: [
        HealthController,
        AuthController,
        DevicesController,
        UsersController,
        GuardianConsentController,
        InstitutesController,
        ContentController,
        EventsController,
        AdminAuthController,
        AdminController,
        AdminContentController,
        AdminUsersController,
        AdminsController,
      ],
      providers: [
        { provide: ENV, useValue: env },
        { provide: Clock, useClass: SystemClock },
        {
          provide: KvStore,
          useFactory: () =>
            env.redisUrl ? new RedisKvStore(env.redisUrl) : new MemoryKvStore(),
        },
        {
          provide: SmsSender,
          useFactory: () =>
            env.smsProvider === 'msg91'
              ? new Msg91SmsSender(env)
              : new ConsoleSmsSender(),
        },
        {
          provide: PlacesProvider,
          useFactory: () =>
            env.googlePlacesApiKey
              ? new GooglePlacesProvider(env.googlePlacesApiKey)
              : new DemoPlacesProvider(),
        },
        PrismaService,
        CryptoService,
        RateLimiter,
        AuthGuard,
        OtpService,
        SessionsService,
        AuthService,
        UsersService,
        GuardianConsentService,
        InstitutesService,
        ContentService,
        AuditService,
        AdminGuard,
        AdminAuthService,
        AdminUsersService,
        AdminsService,
        AnalyticsService,
      ],
    };
  }
}
