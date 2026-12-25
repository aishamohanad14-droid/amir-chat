import { generateKeyPairSync } from 'node:crypto';
import { BadRequestException, NotImplementedException } from '@nestjs/common';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { GooglePlayReceiptVerifier } from './google-play-receipt-verifier.js';

const configNames = [
  'GOOGLE_PLAY_PACKAGE_NAME',
  'GOOGLE_PLAY_SERVICE_ACCOUNT_JSON_BASE64',
  'GOOGLE_PLAY_PRODUCTS',
  'ANDROID_APPLICATION_ID',
] as const;
const originalEnvironment = new Map(
  configNames.map((name) => [name, process.env[name]]),
);

function configureGooglePlay() {
  const { privateKey } = generateKeyPairSync('rsa', {
    modulusLength: 2048,
    privateKeyEncoding: { type: 'pkcs8', format: 'pem' },
    publicKeyEncoding: { type: 'spki', format: 'pem' },
  });
  process.env.GOOGLE_PLAY_PACKAGE_NAME = 'com.amirchat.mobile';
  process.env.ANDROID_APPLICATION_ID = 'com.amirchat.mobile';
  process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON_BASE64 = Buffer.from(
    JSON.stringify({
      client_email: 'play-verifier@example.iam.gserviceaccount.com',
      private_key: privateKey,
    }),
  ).toString('base64');
  process.env.GOOGLE_PLAY_PRODUCTS = JSON.stringify({ coins_1000: 1000 });
}

afterEach(() => {
  for (const [name, value] of originalEnvironment) {
    if (value === undefined) delete process.env[name];
    else process.env[name] = value;
  }
  vi.unstubAllGlobals();
});

describe('GooglePlayReceiptVerifier', () => {
  it('requires server-side product and service-account configuration', async () => {
    for (const name of configNames) delete process.env[name];
    const fetchMock = vi.fn();
    vi.stubGlobal('fetch', fetchMock);

    await expect(
      new GooglePlayReceiptVerifier().verifyAndAcknowledge(
        'purchase-token-that-is-long-enough',
        'coins_1000',
      ),
    ).rejects.toBeInstanceOf(NotImplementedException);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('uses the server product catalog and verifies/acknowledges through Google', async () => {
    configureGooglePlay();
    const fetchMock = vi
      .fn()
      .mockResolvedValueOnce(
        new Response(JSON.stringify({ access_token: 'oauth-access-token' }), {
          status: 200,
        }),
      )
      .mockResolvedValueOnce(
        new Response(
          JSON.stringify({
            acknowledgementState: 0,
            consumptionState: 0,
            orderId: 'GPA.1234-5678-9012-34567',
            purchaseState: 0,
            purchaseTimeMillis: '1797796800000',
          }),
          { status: 200 },
        ),
      )
      .mockResolvedValueOnce(new Response('{}', { status: 200 }));
    vi.stubGlobal('fetch', fetchMock);

    const result = await new GooglePlayReceiptVerifier().verifyAndAcknowledge(
      'purchase-token-that-is-long-enough',
      'coins_1000',
    );

    expect(result).toMatchObject({
      productId: 'coins_1000',
      coins: 1000,
      orderId: 'GPA.1234-5678-9012-34567',
    });
    expect(fetchMock).toHaveBeenCalledTimes(3);
    expect(fetchMock.mock.calls[1][0]).toContain(
      '/purchases/products/coins_1000/tokens/',
    );
    expect(fetchMock.mock.calls[2][1]).toMatchObject({ method: 'POST' });
  });

  it('rejects unpurchased receipts without acknowledging or returning credits', async () => {
    configureGooglePlay();
    const fetchMock = vi
      .fn()
      .mockResolvedValueOnce(
        new Response(JSON.stringify({ access_token: 'oauth-access-token' }), {
          status: 200,
        }),
      )
      .mockResolvedValueOnce(
        new Response(
          JSON.stringify({
            acknowledgementState: 0,
            consumptionState: 0,
            purchaseState: 2,
            purchaseTimeMillis: '1797796800000',
          }),
          { status: 200 },
        ),
      );
    vi.stubGlobal('fetch', fetchMock);

    await expect(
      new GooglePlayReceiptVerifier().verifyAndAcknowledge(
        'purchase-token-that-is-long-enough',
        'coins_1000',
      ),
    ).rejects.toBeInstanceOf(BadRequestException);
    expect(fetchMock).toHaveBeenCalledTimes(2);
  });
});
