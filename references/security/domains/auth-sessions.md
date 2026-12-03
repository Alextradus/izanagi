# Domain: auth-sessions

## When it applies

The project signs users in, issues or verifies sessions, cookies, tokens or API keys, delegates sign-in to OAuth, OIDC or SAML, or lets an account be recovered or linked.

## Classes

- `csrf` **Cross-site request forgery.** A state-changing request authenticated by a cookie is accepted without a token, a same-site cookie or an origin check.
- `session-fixation` **Session not renewed or not revoked.** The session identifier stays the same across sign-in, or survives sign-out, a password change or a privilege change.
- `cookie-scope` **Cookie scope or transport.** A session cookie lacks `Secure`, `HttpOnly` or a narrow `Domain` and `Path`, and a sibling host or plain HTTP can read or set it.
- `jwt-verification` **Token not verified.** A JWT is accepted without checking its signature, its algorithm, its expiry, its issuer or its audience.
- `oauth-callback-binding` **OAuth or OIDC callback not bound.** The callback accepts a code or a token without checking `state`, `nonce`, PKCE or the exact redirect URI.
- `password-reset-flaw` **Weak account recovery.** A reset token is predictable, reusable, long-lived, sent to an address the attacker controls, or does not end the other sessions.
- `account-linking-collision` **Account linking collision.** An external identity is linked to an existing account by an unverified email or a name, so someone else's sign-in takes the account.
- `api-key-scope` **API key not bound to its scope.** An API key reaches resources or tenants beyond the ones it was issued for, or is checked for existence only.
- `mfa-downgrade` **Second factor bypassed.** A path signs in, changes a factor or performs a sensitive action without the second factor the main path requires.
- `forwarded-header-trust` **Forwarded header trusted.** `X-Forwarded-For`, `X-Forwarded-Host` or `Host` from the client decides an identity, a URL in an email or an allow list.
