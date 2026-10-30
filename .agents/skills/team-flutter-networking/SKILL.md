---
name: team-flutter-networking
description: Implement or repair Dio APIs, payload mapping, session handling, token refresh and credential storage in the team's Flutter apps. Use when a feature changes remote data or authentication behavior.
---

# Team Flutter networking

Read the target `DioClient`, interceptor, credential wrapper, auth provider, relevant models and tests before changing a request. Authentication differs across these apps; use the backend contract actually present.

Use [network and auth contracts](references/network-standard.md) for refresh concurrency, error mapping, configuration and payload behavior.

## Workflow

1. Determine base URL/environment, endpoint path, public/protected status, request/response shape, identity type and side effects. Existing endpoints/models/tests are evidence; missing server semantics are a reason to investigate or clarify, not invent them.
2. Keep Dio configuration and interceptors in the existing network layer. Return typed results from feature API adapters. Preserve the existing public client contract while adapting inconsistent `Response` versus `.data` shapes at one boundary.
3. Make changed code testable with an injected client/service. Do not add a second ad hoc Dio instance inside a widget or bypass the session interceptor for convenience.
4. For protected async work, bind account/environment/session identity before it begins. An old response, refresh or queued retry must not authenticate or mutate the next session.
5. For credentials and logging, use the secure-storage and metadata-only rules in the reference. Bundled dotenv values cannot protect privileged secrets.
6. Test the contract at risk: exact payload, malformed response, refresh contention, cancellation, logout race, public endpoint or ambiguous mutation result. Do not call a live production mutation to test an adapter.

Never introduce general automatic POST/payment retries just because a connection failed. First establish whether the server supports idempotency or a status lookup. Distinguish permission denial from expired authentication, and transient connectivity from rejected credentials.
