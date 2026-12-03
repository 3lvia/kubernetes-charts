# Entra ID middleware (`ingress.elviaEntraIDOnly`)

> **Proof of concept.** This is an **Entra ID sign-in middleware**: it requires visitors to sign in with their Elvia
> Entra ID account before any request reaches the application. It is a gate in front of the app, not the app's own
> authentication (for example ElvID). The app still has to authorize users itself.

It follows the same pattern as `ingress.elviaNetworkOnly`, but gates on identity instead of network.

**PoC scope.** In this PoC the middleware and the oauth-proxy are created **locally in the app's namespace** (for
example `core`), by this chart. A full implementation would add them from `3lvia/argocd` and run a **central
instance in the `dns` namespace**, the same way `elviaNetworkOnly` uses the shared `elvia-network-only` middleware.

## When to use it

- **Access from non-Elvia networks.** `elviaEntraIDOnly` can be used when the application is accessed from outside
  the Elvia network or VPN. `elviaNetworkOnly` is a network gate and rejects those callers, while this setting lets
  Elvia employees in from anywhere after they sign in with Entra ID.
  - **Suggested improvement:** make it conditional, so sign-in is only required for callers outside the Elvia
    network. Today it applies to every request.
- **Seamless sign-in when the app also uses Entra ID.** If both the proxy and the application behind it
  authenticate with Entra ID, the second sign-in is seamless. The browser already has an Entra session, so Entra
  signs the user in again without asking for credentials. Only the redirects are visible.
- **Demo note.** For demo purposes this PoC shows an explicit click for each sign in: **Sign in** on the Elvia
  landing page, then the application's own login button. In production these steps would normally flow through
  without extra clicks.

## Enable

```yaml
ingress:
  subdomain: core
  path: /demo-api
  elviaEntraIDOnly: true
```

Cannot be combined with `ingress.routemiddlewares` or `ingress.enforceApiManagement`; the chart fails the render.

## What the chart creates

[oauth2proxy.yaml](./templates/oauth2proxy.yaml) renders these resources **in the app's namespace**:

| Resource | Name | Purpose |
| --- | --- | --- |
| Deployment | `<name>-oauth2-proxy` | [oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/) running the OIDC flow against Entra ID. |
| Service | `<name>-oauth2-proxy` | Port 4180, used by Traefik. |
| Middleware (ForwardAuth) | `<name>-entraid-only` | Traefik asks the proxy on every request whether the user is signed in. |
| ConfigMap | `<name>-oauth2-proxy-templates` | Elvia sign-in landing page. |

[ingressroute.yaml](./templates/ingressroute.yaml) adds `<name>-entraid-only` after `stripprefix`, and an extra route
`<path>/oauth2` (priority 1000) that sends sign-in start and callback straight to the proxy without the middleware.

## Request flow

1. Traefik calls the proxy through the ForwardAuth middleware.
2. **Signed in:** the proxy answers 202 and the request continues to the app.
3. **Not signed in:** the proxy answers with the Elvia landing page. Traefik returns it to the browser.
4. The user clicks **Sign in**, which goes to `/oauth2/start`, then Microsoft, then `/oauth2/callback`, then back to the app.
5. The landing page also checks `/oauth2/auth` in the browser. If the user is already signed in it shows
   **Continue to app**.

The app's own 401 responses (for example an ElvID `/bff/user` check) are not touched. An `errors` middleware was
tried and removed because it replaced them with the landing page.

## Entra ID app registration

The PoC is hardcoded in [oauth2proxy.yaml](./templates/oauth2proxy.yaml) to the **Core-Test** app registration
(single tenant, Elvia only):

| Setting | Value |
| --- | --- |
| Application (client) ID | `6a511df9-0f47-424a-b2a3-a1863307c4da` |
| Directory (tenant) ID | `2186a6ec-c227-4291-9806-d95340bf439d` |
| Platform | **Web** (not SPA: the proxy uses a client secret on the server) |
| Redirect URI | `https://<host><path>/oauth2/callback`, one per app host. Entra has no wildcards. |
| Assignment required | If on, users or a group must be assigned on the enterprise application. |
| Consent | Tenant blocks user consent, so an admin must grant consent for `openid` (Entra also adds `profile` and `offline_access`). |

Consent for a single user, as an admin, with `consentType: Principal` through Graph
(`POST /oauth2PermissionGrants`), or tenant-wide on the enterprise application.

## Required secret

Create this in the app's namespace **before** deploying. Do not commit it.

```powershell
kubectl -n <namespace> create secret generic <name>-oauth2-proxy `
  --from-literal=client-secret='<Core-Test client secret value>' `
  --from-literal=cookie-secret='<random 16, 24 or 32 bytes>'
```

- `client-secret`: the secret **Value** from Core-Test (Certificates & secrets). Use a short-lived one for testing.
- `cookie-secret`: random bytes you generate. It encrypts the session cookie and must be 16, 24 or 32 bytes.

## Proxy settings worth knowing

| Setting | Why |
| --- | --- |
| `--provider=oidc` | The `entra-id` provider is not available in v7.7.1. |
| `--scope=openid` | Smallest scope. Entra still adds `profile` and `offline_access` when prompting for consent. |
| `--oidc-email-claim=sub` | No `email` claim is requested, so the opaque user ID is the identity. |
| `--cookie-samesite=none` | Lets the session cookie be sent on cross-site POSTs from the app's login flow. |
| `--whitelist-domain=<host>` | Allows the return URL after sign-in. |
| `--custom-templates-dir=/templates` | Mounts the Elvia landing page. |

The pod satisfies Pod Security `restricted` and AKS deployment safeguards (runs as 1001, drops all capabilities,
read-only root filesystem, seccomp `RuntimeDefault`).

## Test

```powershell
cd charts\elvia-deployment\helmtest\core-demo-applications
.\set-application.ps1 -Application demo-elvid-bff
.\render-manifest.cmd
.\apply-helm.cmd
```

Use a private window. To sign out of the proxy session, open `https://<host>/oauth2/sign_out`.

## Limitations

- Client ID and tenant ID are hardcoded, and there is one proxy and one secret per app namespace.
- The `X-Auth-Request-User` and `-Email` headers carry the opaque `sub`, not a readable name.
- There is no refresh token, so users sign in again when the session expires.
- Single replica, no network policy for the proxy.

Moving to a central proxy in the `dns` namespace would replace the per-namespace resources with a shared
`elvia-entraid-only` middleware, like `elvia-network-only`. That requires platform ownership of the secret and
a redirect URI for every host.
