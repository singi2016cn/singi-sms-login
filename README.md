# singi-sms-login

Phone number and SMS verification code login for Discourse.

Version: `1.2.2`  
Requires Discourse: `3.5.0+`  
Repository: <https://github.com/singi2016cn/singi-sms-login>  
Community topic: <https://meta.discourse.org/t/418719>  
中文说明：[README.zh_CN.md](README.zh_CN.md)

This plugin adds a regular authentication provider that lets users register and log in with a phone number and an SMS verification code. It is an optional additional login method and does not replace Discourse's built-in email/password login.

## Features

- Phone number + SMS code registration and login.
- Standard provider button, like GitHub or Google.
- Two-row FormKit/ui-kit login form with country-code selector, phone input, code input, and send button.
- Configurable CAPTCHA on the send-code endpoint: invisible Proof of Work by default, with automatic fallback to the `discourse-captcha` plugin or the bundled RuCaptcha image challenge.
- Supports `+86`, `+852`, and `+853` numbers, with an extensible country registry.
- Supports Aliyun SMS and Tencent Cloud SMS.
- Virtual email addresses on the reserved `.invalid` TLD, so Discourse does not try to deliver mail to them.
- Users can add and verify a real email address later from their account settings.
- Existing Discourse gates still apply: invitations, approval, second factor authentication, IP bans, and DiscourseConnect.
- HMAC-hashed verification codes, single-use consumption, attempt limits, and rate limits.
- Optional delivery logs with search, infinite scroll, CSV export, and one-click clear-all. Off by default.
- Configurable log retention: forever, 1 month, 3 months, 6 months, 1 year, or custom days.
- No changes to Discourse core code.

## Installation

In a standard Discourse Docker installation:

```bash
cd /var/discourse
./launcher enter app
cd plugins
git clone https://github.com/singi2016cn/singi-sms-login.git singi-sms-login
exit
./launcher rebuild app
```

Then go to **Admin → Settings → Login**, enable `singi_sms_login_enabled`, and configure one SMS provider.

## How login works

1. The user clicks the phone login button on the login or signup page.
2. They enter their phone number and request a code.
3. They enter the SMS code.
4. The plugin verifies the code and passes the verified identity to Discourse's normal OmniAuth callback.
5. Discourse either logs the user in or takes them through the normal account completion flow.

The login button follows Discourse's default provider behavior:

- With local login enabled, the phone button appears alongside the email/password form.
- With local login disabled, external providers become the main login entry.
- With local login disabled and only one external provider enabled, Discourse automatically redirects to that provider.

## Virtual email addresses

Discourse requires an email address for every user account. This plugin generates one from the normalized phone number:

```text
+8613800138000 -> 8613800138000@sms.invalid
+85291234567   -> 85291234567@sms.invalid
+85366123456   -> 85366123456@sms.invalid
```

The `.invalid` TLD is reserved and Discourse does not deliver mail to it. Users can add and verify a real email address later from their account settings.

If your site uses `allowed_email_domains`, add `sms.invalid` to the allowlist.

## Settings

All settings are under **Admin → Settings → Login → Phone Login**.

| Setting | Description |
| --- | --- |
| `singi_sms_login_enabled` | Enable the provider and login button. |
| `singi_sms_login_button_title` | Label shown on the login button. |
| `singi_sms_login_provider` | SMS provider: `aliyun`, `tencent`, or `test`. The `test` provider logs codes instead of sending SMS. |
| `singi_sms_login_aliyun_access_key` | Aliyun AccessKey ID. |
| `singi_sms_login_aliyun_access_secret` | Aliyun AccessKey secret. |
| `singi_sms_login_aliyun_sign_name` | Aliyun SMS signature. |
| `singi_sms_login_aliyun_template_code` | Aliyun SMS template code. |
| `singi_sms_login_tencent_sdk_app_id` | Tencent Cloud SMS SDK AppId. |
| `singi_sms_login_tencent_secret_id` | Tencent Cloud SecretId. |
| `singi_sms_login_tencent_secret_key` | Tencent Cloud SecretKey. |
| `singi_sms_login_tencent_sign_name` | Tencent Cloud SMS signature. |
| `singi_sms_login_tencent_template_id` | Tencent Cloud SMS template ID. |
| `singi_sms_login_code_ttl_minutes` | Code lifetime in minutes. Default: `5`. |
| `singi_sms_login_resend_seconds` | Resend cooldown in seconds. Default: `60`. |
| `singi_sms_login_max_attempts` | Failed attempts before a code is discarded. Default: `5`. |
| `singi_sms_login_allow_connect_existing_user` | Allow logged-in users to connect a phone number to an existing account. Keep disabled to prevent account takeover. |
| `singi_sms_login_enable_delivery_logging` | Write a delivery record for every code request. Off by default. Records contain full phone numbers and IP addresses. |
| `singi_sms_login_log_retention` | Log retention period: `forever`, `one_month`, `three_months`, `six_months`, `one_year`, or `custom`. |
| `singi_sms_login_log_retention_days` | Custom retention period in days when `singi_sms_login_log_retention` is `custom`. |
| `singi_sms_login_captcha_mode` | CAPTCHA mode for the send-code endpoint: `pow_auto` (default), `pow_only`, `rucaptcha`, `discourse_captcha`, or `none`. |
| `singi_sms_login_captcha_fallback` | Fallback after a PoW failure in `pow_auto` mode: `auto`, `rucaptcha`, `discourse`, or `none`. |
| `singi_sms_login_pow_bits` | PoW difficulty in bits, `12`–`24`. Default: `18`. |
| `singi_sms_login_pow_ttl_seconds` | How long a PoW challenge stays valid, in seconds. Default: `300`. |
| `singi_sms_login_rucaptcha_length` | Character count in the RuCaptcha image, `3`–`7`. Default: `5`. Takes effect after a restart. |

API credentials are marked as secrets and are not sent to the browser.

## Usage notes

- Use a real SMS signature and template approved by your SMS provider.
- To test the full registration and login flow locally, set `singi_sms_login_provider` to `test`. The code is written to the Rails log and no SMS is sent.
- Verification codes are stored as HMAC hashes in `SingiSmsLoginCode`, never as plaintext.
- If `singi_sms_login_enable_delivery_logging` is enabled, each delivery record also stores the plaintext code so admins can troubleshoot a specific request. Leave the setting off if that is not acceptable for your privacy policy.
- Codes expire after `singi_sms_login_code_ttl_minutes`.
- Codes are consumed once after a successful verification.
- Rate limits apply per phone number, per IP, and globally to prevent abuse and unexpected SMS costs.
- The send-code endpoint is protected by CAPTCHA. The default `pow_auto` mode solves an invisible Proof of Work challenge in the browser and only falls back to a visible image challenge when PoW is unavailable or fails.
- By default, users cannot take over an existing account just by entering its phone number.
- If your site uses `allowed_email_domains`, add `sms.invalid` to the allowlist.
- Disabling the plugin removes the login button and plugin routes. Existing associated accounts are preserved.

## Delivery logs

Delivery logging is off by default. Enable `singi_sms_login_enable_delivery_logging` first, then admins can open **Admin → Plugins → Phone Login → Delivery logs** to search verification-code delivery attempts.

The log page supports:

- Phone number search.
- Status and provider filters.
- Infinite scroll loading.
- CSV export.
- Full phone numbers, plus IP address, error message, and user ID, visible to admins only.

Logs are pruned daily according to `singi_sms_login_log_retention`.

## Limitations

- A virtual `.invalid` email address cannot receive email. Email-based password recovery will not work until the user adds a real email address.
- Phone numbers can be recycled by carriers. If account takeover is a concern, require users to add a real email address or keep another login method enabled.
- This plugin does not perform legal identity verification. Local regulations may require additional checks.
- Aliyun and Tencent Cloud are supported for real delivery. The built-in `test` provider only logs codes for local testing. The provider layer is abstracted so more providers can be added later.

## Development

Run tests from the Discourse core root:

```bash
bin/rspec plugins/singi-sms-login/spec --tag '~type:system'
bin/qunit plugins/singi-sms-login/test/javascripts
bin/lint --fix plugins/singi-sms-login
```

The skeleton's system specs require Playwright browsers:

```bash
pnpm playwright-install
bin/rspec plugins/singi-sms-login/spec/system
```

Implementation plans are versioned, one file per release tag, plus the community post draft:

```text
.agent/docs/plans/sms-login-plugin-vX.Y.Z.md
.agent/docs/topic.md
```

## Release process

Versions follow Semantic Versioning 2.0.0 (`MAJOR.MINOR.PATCH`). Each new feature is developed on a `feature-vX.Y.Z` branch and merged into `main` after tests and lint pass.
