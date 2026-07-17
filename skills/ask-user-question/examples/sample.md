# Example: "Add authentication to my API"

Task as given: *"Add authentication to my Express API."* Ambiguous on strategy, session storage,
and scope — a good candidate for this skill rather than guessing.

## 1. Decision points identified

- Auth strategy — session cookies vs JWT vs third-party (Auth0/Clerk) — shapes the whole request
  pipeline, expensive to change later.
- Session storage (only matters if cookies win) — in-memory vs Redis vs DB-backed.
- Scope — just login/logout, or also password reset + email verification?

Storage depends on the strategy answer, so it's deferred to round 2 rather than asked now.

## 2. Round 1 — AskUserQuestion call

```
questions: [
  {
    question: "How should users authenticate?",
    header: "Auth Strategy",
    multiSelect: false,
    options: [
      { label: "Session cookies", description: "Server-side sessions, simplest to reason about, needs sticky sessions or a shared store if you scale to multiple instances." },
      { label: "JWT", description: "Stateless, scales trivially across instances, but revocation and expiry need extra plumbing. Recommended for an API meant to be called by a separate frontend or mobile app." },
      { label: "Auth0 / Clerk (managed)", description: "Fastest to ship, offloads password/reset/MFA entirely, adds an external dependency and monthly cost." }
    ]
  },
  {
    question: "What's in scope for this pass?",
    header: "Auth Scope",
    multiSelect: true,
    options: [
      { label: "Login / logout / signup", description: "The core loop — always in scope." },
      { label: "Password reset", description: "Email-based reset flow." },
      { label: "Email verification", description: "Confirm address on signup before allowing login." }
    ]
  }
]
```

## 3. User's answers

- Auth Strategy: **JWT**
- Auth Scope: **Login / logout / signup**, **Password reset**

## 4. Round 2 — informed by round 1 (revocation now matters because JWT was picked)

```
questions: [
  {
    question: "JWTs need a revocation/expiry story — how do you want logout to behave?",
    header: "Token Lifecycle",
    multiSelect: false,
    options: [
      { label: "Short-lived access token + refresh token", description: "Standard pattern, logout just stops refreshing. Recommended — no server-side blocklist to maintain." },
      { label: "Long-lived token + server-side blocklist", description: "Simpler client, but you now own a revocation store (Redis) and a cleanup job." }
    ]
  }
]
```

User's answer: **Short-lived access token + refresh token** (took the recommendation).

## 5. Closing the loop

Going with JWT auth (short-lived access + refresh tokens) covering login/logout/signup and
password reset — no email verification this pass. Starting with the `/auth` routes and the
refresh-token middleware.

<!-- This is the shape a real transcript takes: identify → ask (batched, 2-4 options each) →
     answers → a second round only where the first round's answer opened a new fork → one-line
     close that names the decisions and moves into work. -->
