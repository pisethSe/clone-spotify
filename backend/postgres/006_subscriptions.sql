-- App Store identity is independent of the email, profile and library.
CREATE TABLE IF NOT EXISTS sidewave_store_accounts (
 user_id integer PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 account_token uuid UNIQUE NOT NULL
);
CREATE TABLE IF NOT EXISTS sidewave_subscriptions (
 environment text NOT NULL CHECK(environment IN ('Demo','Sandbox','Production')),
 original_id text NOT NULL,
 owner integer NOT NULL REFERENCES sidewave_store_accounts(user_id) ON DELETE CASCADE,
 transaction_id text NOT NULL, product text NOT NULL,
 purchased_at timestamptz NOT NULL, expires_at timestamptz NOT NULL,
 signed_at timestamptz NOT NULL,
 revoked boolean NOT NULL DEFAULT false,
 auto_renew boolean, grace_until timestamptz, renewal_at timestamptz,
 PRIMARY KEY(environment,original_id)
);
CREATE INDEX IF NOT EXISTS sidewave_subscription_owner ON sidewave_subscriptions(owner,environment,purchased_at DESC);
CREATE TABLE IF NOT EXISTS sidewave_store_events (
 environment text NOT NULL, event_id text NOT NULL,
 original_id text NOT NULL, transaction_id text NOT NULL,
 product text NOT NULL, kind text NOT NULL, occurred_at timestamptz NOT NULL,
 PRIMARY KEY(environment,event_id),
 FOREIGN KEY(environment,original_id) REFERENCES sidewave_subscriptions ON DELETE CASCADE
);
CREATE INDEX IF NOT EXISTS sidewave_store_history ON sidewave_store_events(environment,original_id,occurred_at DESC);
CREATE TABLE IF NOT EXISTS sidewave_duo (
 environment text NOT NULL, owner integer NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 listener integer NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 accepted boolean NOT NULL DEFAULT false, original_id text NOT NULL,
 PRIMARY KEY(environment,owner), UNIQUE(environment,listener), CHECK(owner<>listener),
 FOREIGN KEY(environment,original_id) REFERENCES sidewave_subscriptions ON DELETE CASCADE
);
