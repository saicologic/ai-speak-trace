import { INestApplication } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { ExpressAdapter } from '@nestjs/platform-express';
import { createApp } from './app-setup';
import { AppModule } from './app.module';

describe('createApp', () => {
  const app = {} as INestApplication;
  let create: jest.SpyInstance;

  beforeEach(() => {
    create = jest.spyOn(NestFactory, 'create').mockResolvedValue(app);
  });

  afterEach(() => {
    create.mockRestore();
  });

  it('ExpressAdapter を明示して渡す（pkg のバイナリでは、NestJS 12 がアダプターを読む import() が失敗するため）', async () => {
    await createApp();

    expect(create).toHaveBeenCalledWith(
      AppModule,
      expect.any(ExpressAdapter),
      undefined,
    );
  });

  it('渡したオプションを、そのまま NestFactory.create に渡す', async () => {
    const options = { logger: false as const };

    await createApp(options);

    expect(create).toHaveBeenCalledWith(
      AppModule,
      expect.any(ExpressAdapter),
      options,
    );
  });

  it('NestFactory.create が作ったアプリを返す', async () => {
    await expect(createApp()).resolves.toBe(app);
  });
});
