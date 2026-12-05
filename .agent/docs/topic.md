# 社区发布帖草稿：singi-sms-login

本文件是 ready-to-post 草稿，发布前替换占位符。

## 标题

插件：Discourse 手机号 + 短信验证码登录（`singi-sms-login`）

## 正文

大家好，

我分享一个正在开发的 Discourse 插件 **singi-sms-login**，它为 Discourse 增加手机号 + 短信验证码注册和登录，作为可选的登录方式。

它不会替换 Discourse 内置的邮箱/密码认证，而是作为普通的认证 provider 接入，行为和现有的 GitHub、Google 等登录按钮完全一致。

### 功能概览

- 用户可以用手机号 + 短信验证码注册或登录。
- 保留邮箱/密码登录，可同时使用。
- 在登录页和注册页以 provider 按钮形式出现。
- 走 Discourse 标准认证回调链，邀请制、用户审批、二步验证、IP 封禁、DiscourseConnect 等核心门禁全部继续生效。
- 支持中国大陆 `+86`、香港 `+852`、澳门 `+853` 号码，国家注册表可扩展更多地区。
- 通过统一 adapter 接口支持阿里云短信和腾讯云短信。
- 手机号作为关联账号标识符存储，不暴露在用户公开资料中。
- 使用保留的 `.invalid` 顶级域生成虚拟邮箱，Discourse 不会向这些地址投递邮件。

### 登录流程

1. 用户在登录页点击手机号登录按钮，和点击其他 provider 按钮一样。
2. 输入手机号，点击发送验证码。
3. 输入收到的短信验证码。
4. 插件验证验证码，把已验证身份交给 Discourse 的 OmniAuth 回调。
5. Discourse 直接登录用户，或引导新用户完成正常的账号补全流程。

如果本地登录关闭且只启用了这一个外部 provider，Discourse 会自动把用户跳转到手机号登录页。

### 虚拟邮箱

Discourse 要求每个账号都有邮箱地址。本插件根据规范化后的手机号自动生成：

```text
+8613800138000 -> 8613800138000@sms.invalid
+85291234567   -> 85291234567@sms.invalid
+85366123456   -> 85366123456@sms.invalid
```

`.invalid` 是 IANA 保留的顶级域，Discourse 不会向它投递邮件。用户注册后可以在账号设置中自行绑定并验证真实邮箱，用于接收通知或找回密码——插件不强制要求。

### 设置项

安装后在 **后台 → 设置 → 登录** 中启用，并配置服务商。

主要设置：

| 设置项 | 说明 |
| --- | --- |
| `singi_sms_login_enabled` | 启用插件和登录按钮 |
| `singi_sms_login_provider` | `aliyun`、`tencent` 或 `test` |
| `singi_sms_login_aliyun_access_key` | 阿里云 AccessKey ID |
| `singi_sms_login_aliyun_access_secret` | 阿里云 AccessKey Secret |
| `singi_sms_login_aliyun_sign_name` | 阿里云短信签名 |
| `singi_sms_login_aliyun_template_code` | 阿里云短信模板 CODE |
| `singi_sms_login_tencent_sdk_app_id` | 腾讯云短信 SDK AppId |
| `singi_sms_login_tencent_secret_id` | 腾讯云 SecretId |
| `singi_sms_login_tencent_secret_key` | 腾讯云 SecretKey |
| `singi_sms_login_tencent_sign_name` | 腾讯云短信签名 |
| `singi_sms_login_tencent_template_id` | 腾讯云短信模板 ID |
| `singi_sms_login_code_ttl_minutes` | 验证码有效期，默认 5 分钟 |
| `singi_sms_login_resend_seconds` | 重发冷却，默认 60 秒 |
| `singi_sms_login_max_attempts` | 最大错误尝试次数，默认 5 |
| `singi_sms_login_allow_connect_existing_user` | 是否允许已登录用户绑定手机号到现有账号 |
| `singi_sms_login_enable_delivery_logging` | 是否记录短信发送日志（关闭时不写数据库），默认关闭 |
| `singi_sms_login_log_retention` | 发送记录保留策略：永久、1/3/6 个月、1 年或自定义 |
| `singi_sms_login_log_retention_days` | 自定义保留天数（当策略为 custom 时） |
| `singi_sms_login_captcha_mode` | 发码人机验证模式：`pow_auto`（默认）、`pow_only`、`rucaptcha`、`discourse_captcha`、`none` |
| `singi_sms_login_captcha_fallback` | PoW 失败后的降级策略：`auto`、`rucaptcha`、`discourse`、`none` |
| `singi_sms_login_pow_bits` / `singi_sms_login_pow_ttl_seconds` | PoW 难度（12–24，默认 18）与挑战有效期（默认 300 秒） |
| `singi_sms_login_rucaptcha_length` | rucaptcha 图片字符数（3–7，默认 5；gem 由插件自动安装） |
| `singi_sms_login_button_title` | 登录按钮显示的文字 |

API 密钥均标记为 secret，不会下发到浏览器。

### 安装

在 Discourse Docker 安装中，编辑 `containers/app.yml`，在 `hooks` 的 `after_code` 块中加入：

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

安装完成后在后台设置中启用 `singi_sms_login_enabled` 并配置短信服务商。

### 使用注意

- 请使用短信服务商审核通过的签名和模板。
- 限流按手机号、IP 和全站三级执行，防止滥用和意外短信费用。
- 验证码只存储 HMAC 哈希，不存储明文。
- 验证码到期自动失效，验证成功后一次性消费。
- 默认禁止通过输入手机号接管已有账号；如需开放，显式开启绑定设置。
- 如果站点设置了 `allowed_email_domains`，请把 `sms.invalid` 加入白名单。
- 关闭插件后登录按钮和路由失效，但已有的关联账号数据保留。

### 已知限制

- 虚拟 `.invalid` 邮箱无法接收邮件，用户需要先绑定真实邮箱才能使用邮件找回密码。
- 手机号可能被运营商回收；如担心账号接管，建议要求用户绑定真实邮箱或保留其他登录方式。
- 本插件不提供法律意义上的实名认证，当地法规可能要求额外校验。
- 第一版只支持阿里云和腾讯云，provider 层已抽象，后续可扩展更多服务商。

### v1.1.0：发送记录和 test 服务商

**发送记录** — 管理员可在 **后台 → 插件 → 手机号登录 → 发送记录** 查看每一次验证码发送请求。每条记录显示完整手机号、短信服务商、状态（`success` / `failed` / `rate_limited` / `invalid_phone`）、IP 地址、用户 ID（如果用户已登录）以及网关返回的错误信息。支持关键词搜索、状态/服务商/日期筛选、无限滚动和 CSV 导出。日志保留策略可配置，每日定时任务自动清理旧记录。所有手机号完整存储和显示，不脱敏。

**test 服务商** — 内置的 `test` 服务商把验证码写入 Rails 日志而不发送真实短信。在本地或 staging 环境不需要阿里云/腾讯云凭据就能完整走通注册和登录流程：

```yaml
singi_sms_login_provider: test
```

```bash
tail -f log/development.log | grep "SingiSmsLogin test code"
```

### v1.2.0：发码人机验证

**默认无感的 PoW** — 点击「发送验证码」时，浏览器本地计算一次工作量证明（SHA-256 前导零），服务端校验后一次性消费挑战。正常用户在后台看不到任何额外步骤，发送按钮会短暂显示“Verifying...”。PoW 失败时按管理员配置的策略自动降级到站点已有的验证码插件，也可以设为 `pow_only` 严格拒绝非 PoW 客户端。

**与现有验证码生态集成** — `discourse_captcha` 模式复用 Discourse 官方 discourse-captcha 插件的 hCaptcha / reCAPTCHA v2/v3 校验链：前端触发原有 behavior transformer，服务端读取 `server_session` 中的 token 并完成 siteverify（含 v3 的 action/score 校验）。`rucaptcha` 模式由插件自动安装 rucaptcha gem，并调用其 controller helper 校验图形验证码。任何未配置或校验失败的情况都会拒绝发码，不会放行。

**审计** — 验证失败会写入一条 `captcha_failed` 发送记录，管理员仍可在发送记录页按 IP / 手机号排查。

### 反馈

欢迎提 issue 和 PR，特别是新服务商接入、更多国家号码格式、账号找回流程等方面的建议。

https://github.com/singi2016cn/singi-sms-login

## 发帖前清单

```text
[ ] 替换 <PLUGIN_REPOSITORY_URL>
[ ] 在 plugin.rb 中填写真实仓库地址
[ ] 发帖后把 meta_topic_id 写入 plugin.rb
[ ] 准备登录按钮、设置页、发送记录页的截图
[ ] 确认最终的服务商列表
```