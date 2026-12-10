import { Controller, Get, HttpStatus } from '@nestjs/common';
import { ApiExcludeController } from '@nestjs/swagger';
import { ApiError } from '../../common/errors';
import { KvStore } from '../../common/kv.store';
import { PrismaService } from '../../common/prisma.service';

/** Load balancer health checks: /health/live (process up) and /health/ready (database and Redis reachable). */
@ApiExcludeController()
@Controller('health')
export class HealthController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly kv: KvStore,
  ) {}

  @Get('live')
  live() {
    return { status: 'ok' };
  }

  @Get('ready')
  async ready() {
    try {
      await this.prisma.$queryRaw`SELECT 1`;
      await this.kv.get('health');
    } catch {
      throw new ApiError(
        HttpStatus.SERVICE_UNAVAILABLE,
        'NOT_READY',
        'Not ready',
      );
    }
    return { status: 'ok' };
  }
}
