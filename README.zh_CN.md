# singi-sms-login

Discourse 手机号 + 短信验证码登录插件。

版本：`1.2.2`  
要求 Discourse：`3.5.0+`  
仓库：<https://github.com/singi2016cn/singi-sms-login>  
社区主题：<https://meta.discourse.org/t/418719>

本插件为 Discourse 增加一个普通的认证提供方，允许用户使用手机号和短信验证码注册、登录。它是一个可选的补充登录方式，不会替换 Discourse 内置的邮箱/密码登录。

[English README](README.md)

## 功能特性

- 手机号 + 短信验证码注册和登录。
- 与 GitHub、Google 等一样的普通登录按钮。
- 使用 FormKit 和 ui-kit 构建两行表单：区号 + 手机号、验证码 + 发送按钮。
- 发码接口可配置人机验证：默认使用无感 PoW 工作量证明，失败时可自动降级到 discourse-captcha 插件或插件内置的 RuCaptcha 图形验证码。
- 支持 `+86`、`+852`、`+853` 号码，并预留其他国家/地区扩展能力。
- 支持阿里云短信和腾讯云短信。
- 使用保留的 `.invalid` 顶级域生成虚拟邮箱，Discourse 不会向这些地址投递邮件。
- 用户可在账号设置中自行绑定并验证真实邮箱。
- Discourse 原有门禁继续生效：邀请制、用户审批、二步验证、IP 封禁、DiscourseConnect。
- 验证码使用 HMAC 哈希存储，单次消费，带尝试次数限制和限流。
- 可选发送记录，支持搜索、无限滚动、CSV 导出和一键清除全部，默认关闭。
- 日志保留策略可配置：永久、1 个月、3 个月、6 个月、1 年或自定义天数。
- 不修改 Discourse core 代码。

## 安装

标准 Discourse Docker 安装方式：

```bash
cd /var/discourse
./launcher enter app
cd plugins
git clone https://github.com/singi2016cn/singi-sms-login.git singi-sms-login
exit
./launcher rebuild app
```

然后进入 **后台 → 设置 → 登录**，启用 `singi_sms_login_enabled`，并配置其中一种短信服务商。

## 登录流程

1. 用户在登录页或注册页点击手机号登录按钮。
2. 输入手机号并获取验证码。
3. 输入短信验证码。
4. 插件验证验证码，并把已验证的身份交给 Discourse 标准的 OmniAuth 回调。
5. Discourse 直接登录用户，或引导新用户完成正常的账号补全流程。

登录按钮遵循 Discourse 默认的 provider 行为：

- 本地登录开启时，手机号按钮与邮箱/密码表单并存。
- 本地登录关闭后，外部登录方式成为主要入口。
- 本地登录关闭且只剩一个外部登录方式时，Discourse 会自动跳转到该登录方式。

## 虚拟邮箱

Discourse 要求每个账号都有邮箱地址。本插件会根据规范化后的手机号生成邮箱：

```text
+8613800138000 -> 8613800138000@sms.invalid
+85291234567   -> 85291234567@sms.invalid
+85366123456   -> 85366123456@sms.invalid
```

`.invalid` 是保留顶级域，Discourse 不会向它投递邮件。用户之后可以在账号设置中添加并验证真实邮箱。

如果站点设置了 `allowed_email_domains`，请把 `sms.invalid` 加入白名单。

## 设置项

所有设置都位于 **后台 → 设置 → 登录 → 手机号登录**。

| 设置项 | 说明 |
| --- | --- |
| `singi_sms_login_enabled` | 启用插件和登录按钮。 |
| `singi_sms_login_button_title` | 登录按钮标题。 |
| `singi_sms_login_provider` | 短信服务商：`aliyun`、`tencent` 或 `test`。`test` 只把验证码写入日志，不发送短信。 |
| `singi_sms_login_aliyun_access_key` | 阿里云 AccessKey ID。 |
| `singi_sms_login_aliyun_access_secret` | 阿里云 AccessKey Secret。 |
| `singi_sms_login_aliyun_sign_name` | 阿里云短信签名。 |
| `singi_sms_login_aliyun_template_code` | 阿里云短信模板 CODE。 |
| `singi_sms_login_tencent_sdk_app_id` | 腾讯云短信 SDK AppId。 |
| `singi_sms_login_tencent_secret_id` | 腾讯云 SecretId。 |
| `singi_sms_login_tencent_secret_key` | 腾讯云 SecretKey。 |
| `singi_sms_login_tencent_sign_name` | 腾讯云短信签名。 |
| `singi_sms_login_tencent_template_id` | 腾讯云短信模板 ID。 |
| `singi_sms_login_code_ttl_minutes` | 验证码有效期，单位分钟。默认 `5`。 |
| `singi_sms_login_resend_seconds` | 重新发送冷却时间，单位秒。默认 `60`。 |
| `singi_sms_login_max_attempts` | 验证码作废前的错误尝试次数。默认 `5`。 |
| `singi_sms_login_allow_connect_existing_user` | 是否允许已登录用户把手机号绑定到现有账号。为防止账号接管，建议保持关闭。 |
| `singi_sms_login_enable_delivery_logging` | 每次发码请求是否写入发送记录。默认关闭。记录包含完整手机号和 IP 地址。 |
| `singi_sms_login_log_retention` | 日志保留策略：`forever`、`one_month`、`three_months`、`six_months`、`one_year` 或 `custom`。 |
| `singi_sms_login_log_retention_days` | 当保留策略为 `custom` 时的保留天数。 |
| `singi_sms_login_captcha_mode` | 发码接口的人机验证模式：`pow_auto`（默认）、`pow_only`、`rucaptcha`、`discourse_captcha` 或 `none`。 |
| `singi_sms_login_captcha_fallback` | `pow_auto` 模式下 PoW 失败后的降级策略：`auto`、`rucaptcha`、`discourse` 或 `none`。 |
| `singi_sms_login_pow_bits` | PoW 难度位数，范围 `12`–`24`。默认 `18`。 |
| `singi_sms_login_pow_ttl_seconds` | PoW 挑战有效时长，单位秒。默认 `300`。 |
| `singi_sms_login_rucaptcha_length` | RuCaptcha 图片字符数，范围 `3`–`7`。默认 `5`，重启站点后生效。 |

API 密钥均标记为 secret，不会下发到浏览器。

## 使用注意事项

- 请使用短信服务商审核通过的签名和模板。
- 本地测试完整注册和登录流程时，把 `singi_sms_login_provider` 设为 `test`。验证码会写入 Rails 日志，不会发送短信。
- 验证码在 `SingiSmsLoginCode` 中只存 HMAC 哈希，不存明文。
- 如果开启了 `singi_sms_login_enable_delivery_logging`，发送记录里会额外保存明文验证码，方便管理员排查某次请求。若隐私政策不接受，请保持该开关关闭。
- 验证码在 `singi_sms_login_code_ttl_minutes` 分钟后过期。
- 验证码验证成功后会被单次消费。
- 限流按手机号、IP 和全站三级执行，防止滥用和短信费用损失。
- 发码接口受人机验证保护。默认 `pow_auto` 模式在浏览器本地无感求解 PoW，只有 PoW 不可用或失败时才降级为可见的图形验证码。
- 默认情况下，用户不能仅凭输入手机号接管已有账号。
- 如果站点启用了 `allowed_email_domains`，请加入 `sms.invalid`。
- 关闭插件后，登录按钮和插件路由会失效；已有的关联账号数据会保留。

## 发送记录

发送记录默认关闭。先开启 `singi_sms_login_enable_delivery_logging`，之后管理员可在 **后台 → 插件 → 手机号登录 → 发送记录** 中查看验证码发送尝试。

页面支持：

- 手机号搜索。
- 状态和服务商筛选。
- 下拉无限滚动加载。
- CSV 导出。
- 完整手机号、IP 地址、错误信息和用户 ID，仅管理员可见。

日志会按 `singi_sms_login_log_retention` 配置每天自动清理。

## 限制

- 虚拟 `.invalid` 邮箱无法接收邮件。用户添加真实邮箱前，无法通过邮件找回密码。
- 手机号可能被运营商回收。如果担心账号接管，建议要求用户绑定真实邮箱，或保留其他登录方式。
- 本插件不提供法律意义上的实名认证。当地法规可能要求额外校验。
- 真实发送支持阿里云和腾讯云。内置的 `test` 服务商只记录验证码，用于本地测试。服务商层已抽象，后续可扩展更多服务商。

## 开发

在 Discourse core 根目录执行：

```bash
bin/rspec plugins/singi-sms-login/spec --tag '~type:system'
bin/qunit plugins/singi-sms-login/test/javascripts
bin/lint --fix plugins/singi-sms-login
```

骨架自带的系统测试需要 Playwright 浏览器：

```bash
pnpm playwright-install
bin/rspec plugins/singi-sms-login/spec/system
```

实施计划按版本留存，每个 tag 一个文件，另有社区发布帖草稿：

```text
.agent/docs/plans/sms-login-plugin-vX.Y.Z.md
.agent/docs/topic.md
```

## 发布流程

版本遵循 Semantic Versioning 2.0.0（`MAJOR.MINOR.PATCH`）。每个新功能在 `feature-vX.Y.Z` 分支开发，通过测试和 lint 后合并到 `main`。
