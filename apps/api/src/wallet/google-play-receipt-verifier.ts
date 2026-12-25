import {
  BadRequestException,
  Injectable,
  NotImplementedException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { createSign } from 'node:crypto';

interface GoogleServiceAccount {
  client_email?: unknown;
  private_key?: unknown;
}

interface GooglePlayProductPurchase {
  acknowledgementState?: unknown;
  consumptionState?: unknown;
  orderId?: unknown;
  purchaseState?: unknown;
  purchaseTimeMillis?: unknown;
}

export interface VerifiedGooglePurchase {
  productId: string;
  coins: number;
  orderId: string;
  purchasedAt: Date;
}

@Injectable()
export class GooglePlayReceiptVerifier {
  async verifyAndAcknowledge(
    purchaseToken: string,
    productId: string,
  ): Promise<VerifiedGooglePurchase> {
    if (
      typeof purchaseToken !== 'string' ||
      purchaseToken.trim().length < 16 ||
      purchaseToken.length > 2048
    ) {
      throw new BadRequestException('Purchase token is invalid');
    }
    if (
      typeof productId !== 'string' ||
      !/^[a-zA-Z0-9._-]{1,128}$/.test(productId)
    ) {
      throw new BadRequestException('Product id is invalid');
    }

    const config = this.readConfiguration();
    const coins = config.products[productId];
    if (!Number.isSafeInteger(coins) || coins <= 0) {
      throw new BadRequestException('Unknown coin product');
    }

    const accessToken = await this.createAccessToken(config.serviceAccount);
    const purchaseUrl = this.purchaseUrl(
      config.packageName,
      productId,
      purchaseToken,
    );
    const purchaseResponse = await this.googleRequest(purchaseUrl, accessToken);
    const purchase = this.parsePurchase(purchaseResponse);
    if (purchase.purchaseState !== 0 || purchase.consumptionState !== 0) {
      throw new BadRequestException('Purchase is not eligible for credit');
    }
    if (
      typeof purchase.orderId !== 'string' ||
      purchase.orderId.trim().length === 0
    ) {
      throw new BadRequestException('Purchase receipt is incomplete');
    }

    const purchasedAt = new Date(Number(purchase.purchaseTimeMillis));
    if (!Number.isFinite(purchasedAt.getTime())) {
      throw new BadRequestException('Purchase timestamp is invalid');
    }

    if (purchase.acknowledgementState === 0) {
      await this.googleRequest(`${purchaseUrl}:acknowledge`, accessToken, {
        method: 'POST',
        body: JSON.stringify({}),
        headers: { 'content-type': 'application/json' },
      });
    } else if (purchase.acknowledgementState !== 1) {
      throw new BadRequestException(
        'Purchase acknowledgement state is invalid',
      );
    }

    return { productId, coins, orderId: purchase.orderId, purchasedAt };
  }

  private readConfiguration(): {
    packageName: string;
    products: Record<string, number>;
    serviceAccount: { clientEmail: string; privateKey: string };
  } {
    const packageName = process.env.GOOGLE_PLAY_PACKAGE_NAME?.trim();
    const rawAccount = process.env.GOOGLE_PLAY_SERVICE_ACCOUNT_JSON_BASE64;
    const rawProducts = process.env.GOOGLE_PLAY_PRODUCTS;
    if (!packageName || !rawAccount || !rawProducts) {
      throw new NotImplementedException(
        'Google Play verification is not configured on the server',
      );
    }
    if (
      process.env.ANDROID_APPLICATION_ID?.trim() &&
      process.env.ANDROID_APPLICATION_ID.trim() !== packageName
    ) {
      throw new NotImplementedException(
        'Google Play package configuration does not match the Android application id',
      );
    }

    try {
      const account = JSON.parse(
        Buffer.from(rawAccount, 'base64').toString('utf8'),
      ) as GoogleServiceAccount;
      const parsedProducts = JSON.parse(rawProducts) as unknown;
      if (
        typeof account.client_email !== 'string' ||
        typeof account.private_key !== 'string' ||
        !account.private_key.includes('PRIVATE KEY') ||
        !this.isRecord(parsedProducts) ||
        Object.entries(parsedProducts).some(
          ([id, coins]) =>
            !/^[a-zA-Z0-9._-]{1,128}$/.test(id) ||
            typeof coins !== 'number' ||
            !Number.isSafeInteger(coins) ||
            coins <= 0,
        )
      ) {
        throw new Error('Invalid Google Play server configuration');
      }
      return {
        packageName,
        products: parsedProducts as Record<string, number>,
        serviceAccount: {
          clientEmail: account.client_email,
          privateKey: account.private_key,
        },
      };
    } catch {
      throw new NotImplementedException(
        'Google Play server configuration is invalid',
      );
    }
  }

  private async createAccessToken(account: {
    clientEmail: string;
    privateKey: string;
  }): Promise<string> {
    const now = Math.floor(Date.now() / 1000);
    const assertion = this.signServiceAccountAssertion(account, now);
    let response: Response;
    try {
      response = await fetch('https://oauth2.googleapis.com/token', {
        method: 'POST',
        headers: { 'content-type': 'application/x-www-form-urlencoded' },
        body: new URLSearchParams({
          grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
          assertion,
        }),
        signal: AbortSignal.timeout(10_000),
      });
    } catch {
      throw new ServiceUnavailableException(
        'Google Play authorization is temporarily unavailable',
      );
    }
    if (!response.ok) {
      throw new ServiceUnavailableException(
        'Google Play authorization was rejected',
      );
    }
    const payload: unknown = await this.readJson(response);
    if (
      !this.isRecord(payload) ||
      typeof payload.access_token !== 'string' ||
      payload.access_token.length === 0
    ) {
      throw new ServiceUnavailableException(
        'Google Play authorization returned an invalid response',
      );
    }
    return payload.access_token;
  }

  private signServiceAccountAssertion(
    account: { clientEmail: string; privateKey: string },
    now: number,
  ): string {
    const header = this.encodeBase64Url({
      alg: 'RS256',
      typ: 'JWT',
    });
    const claims = this.encodeBase64Url({
      iss: account.clientEmail,
      scope: 'https://www.googleapis.com/auth/androidpublisher',
      aud: 'https://oauth2.googleapis.com/token',
      iat: now,
      exp: now + 3600,
    });
    const signingInput = `${header}.${claims}`;
    const signer = createSign('RSA-SHA256');
    signer.update(signingInput);
    signer.end();
    return `${signingInput}.${signer.sign(account.privateKey).toString('base64url')}`;
  }

  private purchaseUrl(
    packageName: string,
    productId: string,
    purchaseToken: string,
  ): string {
    return [
      'https://androidpublisher.googleapis.com/androidpublisher/v3/applications',
      encodeURIComponent(packageName),
      'purchases/products',
      encodeURIComponent(productId),
      'tokens',
      encodeURIComponent(purchaseToken),
    ].join('/');
  }

  private async googleRequest(
    url: string,
    accessToken: string,
    init: RequestInit = {},
  ): Promise<unknown> {
    let response: Response;
    try {
      const headers = new Headers(init.headers);
      headers.set('authorization', `Bearer ${accessToken}`);
      response = await fetch(url, {
        ...init,
        headers,
        signal: AbortSignal.timeout(10_000),
      });
    } catch {
      throw new ServiceUnavailableException(
        'Google Play receipt verification is temporarily unavailable',
      );
    }
    if (response.status === 400 || response.status === 404) {
      throw new BadRequestException(
        'Google Play rejected the purchase receipt',
      );
    }
    if (!response.ok) {
      throw new ServiceUnavailableException(
        'Google Play receipt verification failed',
      );
    }
    return this.readJson(response);
  }

  private async readJson(response: Response): Promise<unknown> {
    try {
      return await response.json();
    } catch {
      throw new ServiceUnavailableException(
        'Google Play returned an invalid response',
      );
    }
  }

  private parsePurchase(value: unknown): GooglePlayProductPurchase {
    if (!this.isRecord(value)) {
      throw new BadRequestException('Google Play purchase response is invalid');
    }
    return value;
  }

  private encodeBase64Url(value: Record<string, string | number>): string {
    return Buffer.from(JSON.stringify(value)).toString('base64url');
  }

  private isRecord(value: unknown): value is Record<string, unknown> {
    return typeof value === 'object' && value !== null && !Array.isArray(value);
  }
}
