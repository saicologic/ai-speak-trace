import { INestApplication } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { ExpressAdapter } from '@nestjs/platform-express';
import { readFileSync } from 'fs';
import { join } from 'path';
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

describe('main.ts', () => {
  // main.ts は読み込むだけで設定・キーチェーンを読み、外への通信を絞るため、ソースで確かめる
  const source = readFileSync(join(__dirname, 'main.ts'), 'utf-8');

  it('createApp でアプリを作る（NestFactory.create を直接呼ぶと、pkg のバイナリが起動しない）', () => {
    expect(source).toMatch(/\bcreateApp\(/);
    expect(source).not.toMatch(/\bNestFactory\b/);
  });
});
