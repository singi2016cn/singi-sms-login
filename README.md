# singi-sms-login

Phone number and SMS verification code login for Discourse.

This plugin adds a regular authentication provider that lets users register and log in with `+86`, `+852`, or `+853` phone numbers. It does not replace local email/password login.

Implementation plan, tests, and the community post draft live under `.agent/docs/`.

## Install

```bash
cd /var/discourse
./launcher enter app
cd plugins
git clone https://github.com/singi2016cn/singi-sms-login.git singi-sms-login
exit
./launcher rebuild app
```

Enable `singi_sms_login_enabled` in **Admin → Settings → Login** and configure either Aliyun or Tencent Cloud SMS.

## Virtual email addresses

Discourse requires an email address for every account. This plugin uses the reserved `.invalid` TLD:

```text
+8613800138000 -> 8613800138000@sms.invalid
```

Discourse does not deliver mail to `.invalid` addresses. Users can add and verify a real email address later from their account settings.

If your site uses `allowed_email_domains`, add `sms.invalid` to the allowlist.

## Settings

- `singi_sms_login_enabled` — enable the provider.
- `singi_sms_login_button_title` — login button label.
- `singi_sms_login_provider` — `aliyun` or `tencent`.
- Aliyun: access key, access secret, sign name, template code.
- Tencent: SDK AppId, secret id, secret key, sign name, template id.
- `singi_sms_login_code_ttl_minutes` — code lifetime.
- `singi_sms_login_resend_seconds` — resend cooldown.
- `singi_sms_login_max_attempts` — failed attempts before a code is discarded.
- `singi_sms_login_allow_connect_existing_user` — keep disabled unless you want phone-to-account connection.

## Notes

- Codes are stored as HMAC hashes, never plaintext.
- Rate limits apply per phone number, per IP, and globally.
- Verification codes are consumed once.
- Existing Discourse gates still apply: invitations, approval, second factor, IP bans, and DiscourseConnect.
- Disabling the plugin removes the login button and plugin routes; associated accounts are preserved.

## Development

Run tests from the Discourse core root:

```bash
bin/rspec plugins/singi-sms-login/spec
bin/lint --fix plugins/singi-sms-login
```
