大家好，

我分享一个 Discourse 插件 **singi-sms-login**，它为 Discourse 增加手机号 + 短信验证码注册和登录，作为可选的登录方式。

它不会替换 Discourse 内置的邮箱/密码认证，而是作为普通的认证 provider 接入，行为和现有的 GitHub、Google 等登录按钮完全一致。

仓库地址：https://github.com/singi2016cn/singi-sms-login

> 请在生产环境中谨慎使用。部分功能仍缺少真实配置、尚未实测，详见下方「测试招募与测试状态」。

### 测试招募与测试状态

欢迎大家安装测试，遇到问题直接回帖，我会及时处理。

**已验证：**

- 阿里云短信：注册、登录、发码全流程完整验证。
- 发码人机验证默认配置（无感 PoW）：已验证。
- 纯图形验证码（RuCaptcha）：已验证。
- 内置 `test` 服务商：已验证。

**未验证，需要你的帮助：**

1. **腾讯云短信**：代码已完成，但没有真实配置，尚未实测。如果你有腾讯云短信配置并愿意协助验证，请私信我。
2. **内置验证码插件（discourse-captcha / hCaptcha / reCAPTCHA）**：`discourse_captcha` 模式的对接代码已完成，但没有站点密钥，尚未实测。如果你有对应配置并愿意协助验证，请私信我。

### 功能概览

- 用户可以用手机号 + 短信验证码注册或登录。
- 标准 provider 按钮形式，和 GitHub、Google 按钮一致。
- 支持中国大陆 `+86`、香港 `+852`、澳门 `+853` 号码，国家注册表可扩展更多地区。
- 支持阿里云短信、腾讯云短信，并内置 `test` 服务商用于本地开发。
- 使用保留的 `.invalid` 顶级域生成虚拟邮箱，Discourse 不会向这些地址投递邮件。
- 用户后续可在账号设置中绑定并验证真实邮箱。
- 验证码使用 HMAC 哈希处理，一次性消费，限制错误尝试次数并执行限流。
- 可选发送记录：每次发码请求都可在后台查看并导出。
- 发码接口可配置人机验证（默认无感 PoW，支持降级）。

### 安装

参考 [Install plugins on a self-hosted site](https://meta.discourse.org/t/install-plugins-on-a-self-hosted-site/19157)。

在 `containers/app.yml` 的 `hooks` → `after_code` 块中加入：

```yaml
hooks:
  after_code:
    - exec:
        cd: $home/plugins
        cmd:
          - git clone https://github.com/singi2016cn/singi-sms-login.git
```

然后重建容器：

```bash
cd /var/discourse
./launcher rebuild app
```

安装完成后进入 **后台 → 设置 → 登录**，启用 `singi_sms_login_enabled` 并配置短信服务商。

### 登录流程

1. 用户在登录页或注册页点击手机号登录按钮。
2. 输入手机号，点击发送验证码。
3. 输入收到的短信验证码。
4. 插件校验验证码，把已验证身份交给 Discourse 标准的 OmniAuth 回调。
5. Discourse 直接登录用户，或引导新用户完成正常的账号补全流程。

登录按钮遵循 Discourse 默认的 provider 行为：

- 本地登录开启时，手机号按钮与邮箱/密码表单并列显示。
- 本地登录关闭时，外部 provider 成为主要登录入口。
- 本地登录关闭且只启用一个外部 provider 时，Discourse 会自动跳转到该 provider。

### 虚拟邮箱

Discourse 要求每个账号都有邮箱地址。本插件根据规范化后的手机号自动生成：

```text
+8613800138000 -> 8613800138000@sms.invalid
+85291234567   -> 85291234567@sms.invalid
+85366123456   -> 85366123456@sms.invalid
```

`.invalid` 是 IANA 保留的顶级域，Discourse 不会向它投递邮件。用户注册后可以在账号设置中自行绑定并验证真实邮箱。

如果站点设置了 `allowed_email_domains`，请把 `sms.invalid` 加入白名单。

### 设置项

所有设置位于 **后台 → 设置 → 登录 → 手机号登录**。

| 设置项 | 说明 |
| --- | --- |
| `singi_sms_login_enabled` | 启用插件和登录按钮 |
| `singi_sms_login_provider` | 短信服务商：`aliyun`、`tencent` 或 `test`，默认 `aliyun` |
| `singi_sms_login_aliyun_access_key` | 阿里云 AccessKey ID |
| `singi_sms_login_aliyun_access_secret` | 阿里云 AccessKey Secret |
| `singi_sms_login_aliyun_sign_name` | 阿里云短信签名 |
| `singi_sms_login_aliyun_template_code` | 阿里云短信模板 CODE |
| `singi_sms_login_tencent_sdk_app_id` | 腾讯云短信 SDK AppId |
| `singi_sms_login_tencent_secret_id` | 腾讯云 SecretId |
| `singi_sms_login_tencent_secret_key` | 腾讯云 SecretKey |
| `singi_sms_login_tencent_sign_name` | 腾讯云短信签名 |
| `singi_sms_login_tencent_template_id` | 腾讯云短信模板 ID |
| `singi_sms_login_code_ttl_minutes` | 验证码有效期（分钟），1–30，默认 `5` |
| `singi_sms_login_resend_seconds` | 重发冷却时间（秒），10–600，默认 `60` |
| `singi_sms_login_max_attempts` | 错误尝试达到该次数后验证码作废，1–20，默认 `5` |
| `singi_sms_login_allow_connect_existing_user` | 允许已登录用户把手机号绑定到现有账号，默认关闭。建议保持关闭以防账号接管 |
| `singi_sms_login_enable_delivery_logging` | 是否记录每次发码请求到数据库，默认 `false`（不写入） |
| `singi_sms_login_log_retention` | 发送记录保留策略：`forever`、`one_month`、`three_months`、`six_months`、`one_year`、`custom`，默认 `one_month` |
| `singi_sms_login_log_retention_days` | 自定义保留天数，1–3650，默认 `30`，仅当策略为 `custom` 时使用 |
| `singi_sms_login_button_title` | 登录按钮显示的文字 |
| `singi_sms_login_captcha_mode` | 发码人机验证模式：`pow_auto`（默认）、`pow_only`、`rucaptcha`、`discourse_captcha`、`none` |
| `singi_sms_login_captcha_fallback` | PoW 失败后的降级策略：`auto`（默认）、`rucaptcha`、`discourse`、`none` |
| `singi_sms_login_pow_bits` | PoW 难度，12–24，默认 `18` |
| `singi_sms_login_pow_ttl_seconds` | PoW 挑战有效期（秒），60–900，默认 `300` |
| `singi_sms_login_rucaptcha_length` | RuCaptcha 图形字符数，3–7，默认 `5`；gem 由插件自动安装 |

API 密钥均标记为 secret，不会下发到浏览器。

### 使用注意

- 请使用短信服务商审核通过的签名和模板。
- 验证码只存储 HMAC 哈希，不存储明文。
- 验证码在 `singi_sms_login_code_ttl_minutes` 后过期，验证成功后一次性消费。
- 限流按手机号、IP 和全站三级执行，防止滥用和意外短信费用。
- 默认禁止通过输入手机号接管已有账号。
- 如果站点设置了 `allowed_email_domains`，请把 `sms.invalid` 加入白名单。
- 关闭插件后登录按钮和插件路由失效，但已有的关联账号数据保留。

### 发送记录

开启 `singi_sms_login_enable_delivery_logging` 后，管理员可在 **后台 → 插件 → 手机号登录 → 发送记录** 查看每一次发码请求。每条记录显示完整手机号、短信服务商、状态（`success` / `failed` / `rate_limited` / `invalid_phone` / `captcha_failed`）、IP 地址、用户 ID（如果已登录）以及网关返回的错误信息。支持关键词搜索、状态/服务商/日期筛选、无限滚动和 CSV 导出。保留策略可配置，每日定时任务自动清理旧记录。手机号完整存储和显示，不脱敏。

### test 服务商

内置的 `test` 服务商把验证码写入 Rails 日志而不发送真实短信。在本地或 staging 环境不需要阿里云/腾讯云凭据就能完整走通注册和登录流程：

```yaml
singi_sms_login_provider: test
```

```bash
tail -f log/development.log | grep "singi-sms-login: [test provider]"
```

### 发码人机验证

**默认无感的 PoW。** 点击「发送验证码」时，浏览器本地计算一次 SHA-256 工作量证明，服务端校验后一次性消费挑战。正常用户看不到任何额外步骤，发送按钮会短暂显示「正在校验...」。PoW 失败时按管理员配置的策略自动降级到站点已有的验证码插件，也可以设为 `pow_only` 严格拒绝非 PoW 客户端。

**与现有验证码生态集成。** `discourse_captcha` 模式复用 Discourse 官方 discourse-captcha 插件的 hCaptcha / reCAPTCHA v2/v3 校验链：前端触发原有 behavior transformer，服务端读取 `server_session` 中的 token 并完成 siteverify（含 v3 的 action/score 校验）。`rucaptcha` 模式由插件自动安装 rucaptcha gem，并调用其 controller helper 校验图形验证码，以居中弹框展示。任何未配置或校验失败的情况都会拒绝发码，不会放行。

**审计。** 验证失败会写入一条 `captcha_failed` 发送记录，管理员仍可在发送记录页按 IP / 手机号排查。

### 已知限制

- 虚拟 `.invalid` 邮箱无法接收邮件，用户需要先绑定真实邮箱才能使用邮件找回密码。
- 手机号可能被运营商回收，短信登录存在 SIM swap 风险。如担心账号接管，建议要求用户绑定真实邮箱，或保留 passkey、TOTP 等其他登录方式。
- 本插件不提供法律意义上的实名认证，当地法规可能要求额外校验步骤。
- 腾讯云短信和 discourse-captcha 模式的代码已完成，但缺少真实配置，尚未实测，详见上方「测试招募与测试状态」。

### 反馈

安装测试后有任何问题，直接在帖子里回帖即可，我会及时处理。也欢迎提 issue 和 PR，特别是新服务商接入、更多国家号码格式、账号找回流程等方面的建议。

https://github.com/singi2016cn/singi-sms-login
