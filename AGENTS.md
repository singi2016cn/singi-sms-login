# singi-sms-login — Agent Guide

Plugin-specific instructions. Loads alongside root `AGENTS.md`.

## 🚫 RED LINE — DO NOT CROSS

**Only modify files under `plugins/singi-sms-login/`.** Never touch Discourse core — that is everything outside this directory, including but not limited to:

- `app/`, `lib/`, `config/`, `spec/` at the Discourse root
- `frontend/discourse/` (Discourse's own Ember app)
- `db/` at the root (plugin migrations live under `plugins/singi-sms-login/db/`)
- Root `AGENTS.md`, root `.rubocop.yml`, root `.rspec`

If a plugin cannot do what you need through documented extension points (engine hooks, SiteSettings, OmniAuth, plugin JS registrations), **STOP and report the blocker**. Do not reach into core to "make it work". The plugin must remain self-contained.

## Project Layout

```
plugin.rb                 name / about / version / authors / meta_topic_id
config/
  routes.rb               Rails routes (singi-sms-login-api/*, omniauth callback)
  settings.yml            SiteSetting definitions (provider, resend_seconds, ...)
locales/                  client_locale (client enums for JS) and server locale YAMLs
lib/                      Rails engine, models, services
  singi_sms_login.rb      Engine entrypoint + OmniAuth provider registration
  models/
    singi_sms_login_code.rb        verification code record
    singi_sms_login_delivery.rb    SMS delivery log
    phone_number.rb                normalized phone value object
    country_registry.rb            country dial code → country code mapping
  services/
    code_verifier.rb         validates phone+code against Code record
    proof_manager.rb         stores/retrieves proof in Rails session (for OmniAuth callback)
    providers/               SMS provider adapters (test, aliyun, ...)
    gateways/                HTTP clients for each provider
  utils/
    json_web_signature.rb    signs/verifies session proof HMAC-SHA256
    phone_normalizer.rb      strips spaces/leading zeros, validates E.164-ish
  controller/
    helpers/controller_helpers.rb  shared before_action: verify csrf, parse params, check rate limit
app/controllers/
  singi_sms_login_api_controller.rb    send_code + verify_code endpoints
  omniauth/
    singi_sms_login/
      callback_controller.rb            consumes ProofManager proof, creates session
frontend/
  components/
    singi-sms-login-form.gjs            phone + code input, send-code countdown, submit
    singi-sms-login-deliveries.gjs      admin delivery log table with filters
  routes.js               mounts singi-sms-login page + admin plugin route
  api/
    singi-sms-login-api.js          fetcher for send_code / verify_code
  models/
    singi-sms-login-delivery.js     Admin model
    singi-sms-login-country.js      Country option list
  initializers/
    singi-sms-login.js              registers omniauth provider button on /login
  lib/
    phone.js                        client-side phone validation
spec/                     RSpec (Ruby backend + system)
test/javascripts/         QUnit (Ember component/integration)
```

## Architecture

Authentication flow:

```
User /login → click "Phone" button → /singi-sms-login (Ember form)
   ↓ "Send code"
POST /singi-sms-login-api/send_code
   → PhoneNormalizer → CountryRegistry lookup
   → CodeVerifier: check can_send? (countdown)
   → SingiSmsLoginCode.create!
   → Provider.adapter.deliver(code, phone)   # test provider just logs
   ↓ "Verify & sign in"
POST /singi-sms-login-api/verify { phone, code }
   → CodeVerifier.verify!  (invalid → :unprocessable_entity + frontend error)
   → ProofManager.store(phone)  (Rails session, signed HMAC-SHA256)
   → redirect_to "/auth/singi_sms_login/callback"
   ↓
OmniAuth callback_controller
   → ProofManager.retrieve   (validates signature, extracts phone)
   → finds or creates User (shared_email), signs in via UsersController
   → redirect_to Discourse home
```

Admin delivery log lives at `/admin/plugins/singi-sms-login/deliveries`, powered by the `admin` module + `frontend/routes.js` + `SingiSmsLoginDelivery` model.

## Toolchain — use `bin/` wrappers

Discourse's `bin/` scripts set up PATH, env vars, plugin loading, Chromium dependencies, etc. Direct calls skip that setup and fail in subtle ways. **Always run from the Discourse root** (`/Users/singi/Documents/projects/ruby/discourse`) — paths point to plugin-relative dirs.

| Purpose | ✅ Correct | ❌ Never use |
|---------|-----------|-------------|
| Start dev server | `bin/dev` | `rails server`, `puma`, `pitchfork` |
| Ruby tests | `bin/rspec plugins/singi-sms-login/spec` | `bundle exec rspec`, `rspec` |
| System tests | `bin/system_rspec plugins/singi-sms-login/spec/system` | `bin/rspec spec/system` |
| JS tests | `bin/qunit plugins/singi-sms-login/test` | `pnpm qunit`, `ember test` |
| Lint | `bin/lint plugins/singi-sms-login` | `eslint`, `rubocop`, `stylelint` |
| Rails console | `bin/rails c` | `rails console` |
| Rails command | `bin/rails <cmd>` | `rails <cmd>` |
| Rake task | `bin/rake <task>` | `rake <task>` |

## Conventions

### Testing

- QUnit tests live in `test/javascripts/` following Ember test naming (`*test.gjs`).
- System tests use Capybara + `bin/system_rspec`. No `type: :system` metadata — directory auto-discovered.
- Unit RSpec in `spec/lib/`, model specs in `spec/models/`, controller specs in `spec/controller/`.
- Use the `test` provider (`SiteSetting.singi_sms_login_provider = "test"`) for test code — it does not hit real SMS gateways.

### Site Settings

In `config/settings.yml`: `enum` for provider is required, `range: min..max` for numeric tunables (e.g. resend seconds). Client-side exposure controlled by `client: true`.

### OmniAuth

Provider name is `singi_sms_login`. Callback URL is `/auth/singi_sms_login/callback`. Do not rename without updating:
- `config/routes.rb`
- Provider registration in `lib/singi_sms_login.rb`
- `frontend/initializers/singi-sms-login.js` (button class + OmniAuth path)
- `ProofManager` HMAC message

## Release

SemVer: `vX.Y.Z` on tags matching `v*.`

| Change | Version bump |
|--------|-------------|
| Patch (tests, docs, config) | `v1.1.x` |
| Minor (new provider, new admin UI) | `v1.2.0` |
| Major (breaking API, OmniAuth rename) | `v2.0.0` |

Branch naming: `feature-vX.Y.Z`. Example: `feature-v1.1.1` for a test-only patch release.

Lint + test before merge:

```bash
cd /Users/singi/Documents/projects/ruby/discourse
bin/lint plugins/singi-sms-login
bin/rspec plugins/singi-sms-login/spec
bin/qunit plugins/singi-sms-login/test
```