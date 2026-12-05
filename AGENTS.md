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

## 分支工作流（必须遵守）

**永远不要直接在 `main` 上提交。** 开始任何功能/修复/文档改动前：

1. 检查当前分支：`git branch --show-current`。如果是 `main`，进入下一步；否则直接在当前 feature 分支上继续。
2. 确定下一个版本号：取已存在的 `feature-v*` 分支中最高的 `vX.Y.Z`，patch +1（例如最高是 `feature-v1.1.1`，新分支就是 `feature-v1.1.2`）。如果已有 tag 比任何 feature 分支都新，则从最新 tag 开始 bump。
3. 从 `main` 创建分支：`git checkout -b feature-vX.Y.Z`。
4. 在这个分支上完成全部改动，跑通 lint + 测试，提交。
5. 合并回 `main` 并打 tag、删分支：
   ```bash
   git checkout main
   git merge --no-ff feature-vX.Y.Z -m "merge: feature-vX.Y.Z"
   git tag vX.Y.Z
   git branch -d feature-vX.Y.Z
   ```
6. 继续下一个任务时回到步骤 1。

### 版本号决策

- 不确定 bump 哪个时，默认 patch（Z+1）。
- 只有在实现了一个独立、可感知的新功能时才 bump minor（Y+1）。
- 每个 feature 分支合并到 main 后立即打 tag，保持 tag 与 feature 分支一一对应。

Lint + test before merge:

```bash
cd /Users/singi/Documents/projects/ruby/discourse
bin/lint plugins/singi-sms-login
bin/rspec plugins/singi-sms-login/spec
bin/qunit plugins/singi-sms-login/test
```

## Plans 文档（版本化留存）

`.agent/docs/plans/` 下的实施计划按 Git 版本命名留存，不使用单独的 `sms-login-plugin.md`。

命名规则：`sms-login-plugin-vX.Y.Z.md`，对应每个 `v*` tag。若连续多个 tag 的 plans 内容相同，合并为 `vX.Y.Z–vX.Y.W.md` 并在标题中注明共用。当前开发中（未打 tag）的版本用 `sms-login-plugin-vX.Y.Z-dev.md`。

发布新版本时，将当前 dev 文件重命名为正式 tag 号，并把内容更新为该版本发布时的最终状态。