const googleAuthMock = vi.hoisted(() => ({
  verifyIdToken: vi.fn(),
}));

vi.mock('google-auth-library', () => ({
  OAuth2Client: class {
    verifyIdToken = googleAuthMock.verifyIdToken;
  },
}));

import { GoogleIdTokenVerifier } from './google-id-token-verifier.js';

describe('GoogleIdTokenVerifier', () => {
  const originalClientId = process.env.GOOGLE_CLIENT_ID;

  afterEach(() => {
    googleAuthMock.verifyIdToken.mockReset();
    if (originalClientId === undefined) delete process.env.GOOGLE_CLIENT_ID;
    else process.env.GOOGLE_CLIENT_ID = originalClientId;
  });

  it('requires a configured OAuth audience without contacting Google', async () => {
    delete process.env.GOOGLE_CLIENT_ID;
    const verifier = new GoogleIdTokenVerifier();

    await expect(verifier.verify('some-token')).rejects.toMatchObject({
      status: 503,
    });
    expect(googleAuthMock.verifyIdToken).not.toHaveBeenCalled();
  });

  it('verifies the token against the configured audience and uses signed claims', async () => {
    process.env.GOOGLE_CLIENT_ID = 'amir-web-client-id';
    googleAuthMock.verifyIdToken.mockResolvedValue({
      getPayload: () => ({
        sub: 'google-subject-1',
        name: 'Ali Ahmad',
      }),
    });
    const verifier = new GoogleIdTokenVerifier();

    await expect(verifier.verify('google-id-token')).resolves.toEqual({
      subject: 'google-subject-1',
      displayName: 'Ali Ahmad',
    });
    expect(googleAuthMock.verifyIdToken).toHaveBeenCalledWith({
      idToken: 'google-id-token',
      audience: 'amir-web-client-id',
    });
  });

  it('rejects verified tokens that do not contain a subject', async () => {
    process.env.GOOGLE_CLIENT_ID = 'amir-web-client-id';
    googleAuthMock.verifyIdToken.mockResolvedValue({
      getPayload: () => ({ name: 'Ali Ahmad' }),
    });
    const verifier = new GoogleIdTokenVerifier();

    await expect(verifier.verify('google-id-token')).rejects.toMatchObject({
      status: 401,
    });
  });
});
