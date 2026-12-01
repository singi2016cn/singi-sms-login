# Community announcement draft: singi-sms-login

This file contains a ready-to-post draft for meta.discourse.org. Replace the placeholders before publishing.

## Title

Plugin: Phone number + SMS code login for Discourse (`singi-sms-login`)

## Body

Hi everyone,

I would like to share a plugin I am building called **singi-sms-login**. It adds phone number + SMS verification code registration and login to Discourse as an optional login method.

This is not a replacement for Discourse’s built-in email/password authentication. It is implemented as a regular authentication provider, so it behaves like the existing GitHub, Google, or other provider buttons.

### What it does

- Lets users sign up or log in with a phone number and an SMS code.
- Keeps email/password login enabled if you want it.
- Works as a normal provider button on the login and signup pages.
- Uses Discourse’s standard authentication callback chain, so invitation-only settings, user approval, second factor authentication, IP bans, and DiscourseConnect provider flows still apply.
- Supports mainland China `+86`, Hong Kong `+852`, and Macau `+853` numbers, with a country registry that can be extended to more regions.
- Supports Aliyun SMS and Tencent Cloud SMS through a common adapter interface.
- Stores phone numbers as associated account identifiers, not as public profile fields.
- Uses virtual email addresses on the reserved `.invalid` TLD, so Discourse does not try to deliver mail to them.

### How the login flow works

1. The user clicks the phone login button, just like any other provider button.
2. They enter their phone number and request a code.
3. They enter the SMS code.
4. The plugin verifies the code and hands the verified identity to Discourse’s OmniAuth callback.
5. Discourse either logs the user in or takes them through the normal account completion flow.

If local login is disabled and this is the only external login provider, Discourse’s default behavior will send users straight to the phone login page.

### Virtual email addresses

Discourse still requires an email address for every user account. This plugin generates one from the normalized phone number:

```text
+8613800138000 -> 8613800138000@sms.invalid
+85291234567   -> 85291234567@sms.invalid
+85366123456   -> 85366123456@sms.invalid
```

The `.invalid` TLD is reserved and Discourse does not deliver email to it. Users who want email notifications or password recovery can add and verify a real email address later from their account settings. The plugin does not force them to do so during signup.

### Settings

After installing the plugin, enable it in **Admin → Settings → Login**, then configure the provider you use.

Main settings:

| Setting | Description |
| --- | --- |
| `singi_sms_login_enabled` | Enables the plugin and login button |
| `singi_sms_login_button_title` | Button label shown on the login page |
| `singi_sms_login_provider` | `aliyun` or `tencent` |
| `singi_sms_login_aliyun_access_key` | Aliyun AccessKey ID |
| `singi_sms_login_aliyun_access_secret` | Aliyun AccessKey secret |
| `singi_sms_login_aliyun_sign_name` | Aliyun SMS signature |
| `singi_sms_login_aliyun_template_code` | Aliyun SMS template code |
| `singi_sms_login_tencent_sdk_app_id` | Tencent Cloud SMS SDK AppId |
| `singi_sms_login_tencent_secret_id` | Tencent SecretId |
| `singi_sms_login_tencent_secret_key` | Tencent SecretKey |
| `singi_sms_login_tencent_sign_name` | Tencent SMS signature |
| `singi_sms_login_tencent_template_id` | Tencent SMS template ID |
| `singi_sms_login_code_ttl_minutes` | Code lifetime, default 5 minutes |
| `singi_sms_login_resend_seconds` | Resend cooldown, default 60 seconds |
| `singi_sms_login_max_attempts` | Maximum failed attempts, default 5 |
| `singi_sms_login_allow_connect_existing_user` | Whether a logged-in user may connect a phone number |

API credentials are marked as secrets and are not sent to the browser.

### Installation

Install the plugin normally:

```bash
cd /var/discourse
./launcher enter app
cd plugins
git clone https://github.com/singi2016cn/singi-sms-login.git singi-sms-login
exit
./launcher rebuild app
```

Then enable `singi_sms_login_enabled` in the admin settings and configure your SMS provider.

### Usage notes

- Use a real SMS signature and template approved by your provider.
- Rate limits are applied per phone number, per IP, and globally to prevent abuse and unexpected SMS costs.
- Codes are stored as HMAC hashes, not plaintext.
- Codes expire and are consumed after a successful verification.
- By default, users cannot take over an existing account just by entering its phone number. Account connection is disabled unless explicitly enabled by the administrator.
- If your site uses `allowed_email_domains`, add `sms.invalid` to the allowlist.
- If you disable the plugin, the login button and plugin routes disappear, but existing associated accounts are preserved.

### Known limitations

- A virtual `.invalid` email address cannot receive email, so email-based password recovery will not work until the user adds a real email address.
- Phone numbers can be recycled by carriers. If you are concerned about account takeover, require users to add a real email address or keep another login method enabled.
- This plugin does not provide legal identity verification. Local regulations may require additional checks.
- Only Aliyun and Tencent Cloud are supported in the first version. The provider layer is abstracted so more providers can be added.

### Feedback

Feedback and pull requests are welcome, especially around additional providers, more country formats, and account recovery flows.

https://github.com/singi2016cn/singi-sms-login

## Checklist before posting

```text
[ ] Replace <PLUGIN_REPOSITORY_URL>
[ ] Add a real repository URL in plugin.rb
[ ] Add meta_topic_id to plugin.rb after posting
[ ] Confirm screenshots of the login button and settings page
[ ] Confirm final provider list
[ ] Decide whether to include a Chinese translation in the topic
```
