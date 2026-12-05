# singi-sms-login 实施计划 v1.1.1-dev

- Git tag：HEAD（未打 tag）
- 包含：M1-M6 核心功能 + v1.1.0 发送记录 + v1.1.1 测试完善
- 日期：2026-12-05
- 插件目录：`plugins/singi-sms-login`
- 命名空间：`SingiSmsLogin` / `singi_sms_login`
- Provider name：`singi_sms_login`
- 登录页：`/singi-sms-login`

## 1. 目标

提供一个手机号 + 短信验证码的注册/登录插件，作为 Discourse 现有的邮箱/密码登录之外的可选登录方式。

插件不替换核心认证体系，而是作为标准 `auth_provider` 接入 OmniAuth 回调链，继续复用 Discourse 的邀请、审批、二步验证、封禁 IP、DiscourseConnect Provider 等门禁。

## 2. 已确认的产品决策

1. 虚拟邮箱使用保留的 `.invalid` TLD，例如 `8613800138000@sms.invalid`。
   - 核心 `Email::Sender` 不投递 `.invalid` 地址。
   - 核心 `Auth::Result#apply_user_attributes!` 对 `.invalid` 邮箱有特殊覆盖处理。
   - 不强制用户填写真实邮箱；登录后可自行通过标准 Discourse 流程验证真实邮箱。
2. 短信服务商首个版本支持阿里云和腾讯云，通过统一 adapter 抽象。
3. 支持国际号码，首批覆盖 `+86`、`+852`、`+853`，以国家/区号注册表方式预留其他国家扩展。
4. 保留邮箱和密码登录，不隐藏本地登录。
5. 手机号登录是普通 provider 按钮，行为与 GitHub 等其他登录方式一致。
   - 本地登录开启时，本地表单和 SMS 按钮并存。
   - 本地登录关闭后，外部按钮成为主要入口。
   - 本地登录关闭且只剩一个外部 provider 时，核心自动跳转。
6. 不把手机号验证码表单注入登录页作为主登录方式。

## 3. 骨架初始化

骨架已使用官方 rake 任务生成，不手工创建：

```bash
cd /Users/singi/Documents/projects/ruby/discourse
bin/rake 'plugin:create[singi-sms-login]'
```

生成时已自动完成：

- 克隆 `discourse/discourse-plugin-skeleton`
- 重建独立 git 仓库，分支 `main`
- 目录重命名为 `lib/singi_sms_login/`、`app/controllers/singi_sms_login/`
- 占位符替换为 `SingiSmsLogin` / `singi_sms_login` / `singi-sms-login`
- 生成 CI、lint、测试配置

后续只修改骨架已生成的文件，并新增骨架没有的文件。

## 4. 整体流程

```text
登录页 SMS 按钮
  -> GET  /singi-sms-login             Ember 路由渲染表单
  -> POST /singi-sms-login-api/code    发送验证码
  -> POST /singi-sms-login-api/verify  校验并生成一次性 proof
  -> GET  /auth/singi_sms_login/callback
  -> Users::OmniauthCallbacksController#complete
  -> 老用户直接登录 / 新用户进入注册补全
  -> 用户登录后可自行验证真实邮箱
```

`verify` 成功后把一次性 proof 写入 `server_session`，在 strategy 的 `callback_phase` 中消费，防止重放。

## 5. 身份模型

- `UserAssociatedAccount.provider_name` = `singi_sms_login`
- `UserAssociatedAccount.provider_uid` = E.164 手机号，例如 `+8613800138000`
- `User.email` = E.164 去掉 `+` 后拼接 `@sms.invalid`
  - `+8613800138000` -> `8613800138000@sms.invalid`
  - `+85291234567` -> `85291234567@sms.invalid`
- 用户名交给核心 `Auth::Result#resolve_username` / `UserNameSuggester` 生成或预填，不自行实现唯一性逻辑。
- `primary_email_verified?` 返回 `true`，因为手机号验证码已作为注册凭证。
- 默认不设置 `skip_email_validation`。如果站点配置了 `allowed_email_domains`，管理员需要把 `sms.invalid` 加入允许列表。

## 6. Site settings

`config/settings.yml` 规划：

```yaml
singi_sms_login:
  singi_sms_login_enabled:
    default: false
    client: true
    validator: "AuthProviderCredentialsValidator"
    area: "singi_sms_login"

  singi_sms_login_button_title:
    default: "Sign in with phone"
    client: true
    area: "singi_sms_login"

  singi_sms_login_provider:
    default: "aliyun"
    client: false
    area: "singi_sms_login"

  singi_sms_login_aliyun_access_key:
    default: ""
    secret: true
    client: false
    area: "singi_sms_login"

  singi_sms_login_aliyun_access_secret:
    default: ""
    secret: true
    client: false
    area: "singi_sms_login"

  singi_sms_login_aliyun_sign_name:
    default: ""
    client: false
    area: "singi_sms_login"

  singi_sms_login_aliyun_template_code:
    default: ""
    client: false
    area: "singi_sms_login"

  singi_sms_login_tencent_sdk_app_id:
    default: ""
    client: false
    area: "singi_sms_login"

  singi_sms_login_tencent_secret_id:
    default: ""
    secret: true
    client: false
    area: "singi_sms_login"

  singi_sms_login_tencent_secret_key:
    default: ""
    secret: true
    client: false
    area: "singi_sms_login"

  singi_sms_login_tencent_sign_name:
    default: ""
    client: false
    area: "singi_sms_login"

  singi_sms_login_tencent_template_id:
    default: ""
    client: false
    area: "singi_sms_login"

  singi_sms_login_code_ttl_minutes:
    default: 5
    client: false
    area: "singi_sms_login"

  singi_sms_login_resend_seconds:
    default: 60
    client: false
    area: "singi_sms_login"

  singi_sms_login_max_attempts:
    default: 5
    client: false
    area: "singi_sms_login"

  singi_sms_login_allow_connect_existing_user:
    default: false
    client: false
    area: "singi_sms_login"
```

后台分组：

```ruby
register_site_setting_area("singi_sms_login")
register_admin_config_login_route("singi_sms_login")
```

`plugin.rb` 顶层注册 provider，不能放进 `after_initialize`：

```ruby
auth_provider(
  authenticator: SingiSmsLogin::Authenticator.new,
  custom_url: "/singi-sms-login",
  icon: "mobile-screen-button",
  title_setting: "singi_sms_login_button_title"
)
```

## 7. 文件规划

骨架已生成，后续修改：

| 文件 | 操作 |
|---|---|
| `plugin.rb` | 填写 about/meta_topic/url/authors；注册 area、login route、provider |
| `README.md` | 写安装、配置、使用说明 |
| `config/settings.yml` | 加入完整 site settings |
| `config/routes.rb` | 加 `code`、`verify` 路由，保留 engine mount |
| `config/locales/client.en.yml` | 按钮标题、错误提示、页面文案 |
| `lib/singi_sms_login/engine.rb` | 保持 engine 定义，必要时调整 isolate namespace |
| `app/controllers/singi_sms_login/examples_controller.rb` | 替换为实际 controllers |

新增：

```text
db/migrate/<timestamp>_create_singi_sms_login_codes.rb

app/models/singi_sms_login_code.rb

app/controllers/singi_sms_login/
  sign_in_controller.rb
  codes_controller.rb
  verifications_controller.rb

app/views/singi_sms_login/sign_in/
  show.html.erb

app/services/singi_sms_login/
  code_generator.rb
  code_verifier.rb
  sms_sender.rb
  proof_manager.rb

lib/singi_sms_login/
  authenticator.rb
  omniauth_strategy.rb
  phone_number.rb
  country_registry.rb
  sms_providers/
    base.rb
    aliyun.rb
    tencent.rb

config/locales/server.en.yml
config/locales/client.zh_CN.yml
config/locales/server.zh_CN.yml

spec/
  models/singi_sms_login_code_spec.rb
  services/singi_sms_login/
  controllers/singi_sms_login/
  lib/singi_sms_login/
  requests/singi_sms_login_spec.rb

test/javascripts/
  components/singi-sms-login-test.js
```

## 8. 后端组件

### 8.1 手机注册与验证表

表 `singi_sms_login_codes`：

| 字段 | 类型 | 说明 |
|---|---|---|
| `phone` | string | E.164 手机号 |
| `code_hash` | string | HMAC-SHA256，不存明文 |
| `attempts` | integer | 原子递增 |
| `expires_at` | datetime | 过期时间 |
| `consumed_at` | datetime | 消费时间 |
| `created_at` / `updated_at` | datetime | 标准字段 |

索引：`phone`、`expires_at`、`consumed_at`。

验证码逻辑参考核心 `EmailLoginCode`：

- 6 位数字。
- HMAC key 使用 `GlobalSetting.safe_secret_key_base`。
- 原子递增 attempts，超过上限作废。
- `ActiveSupport::SecurityUtils.secure_compare`。
- `consume!` 原子消费，防并发重放。

### 8.2 限流

三级限流：

- 每手机号：`singi_sms_login_phone:#{phone}`，默认 60 秒一次。
- 每 IP：`singi_sms_login_ip:#{ip}`，默认每小时 10 次。
- 全局短信预算：防止账单损失。

使用 `RateLimiter`，429 响应由核心 `ApplicationController` 统一处理。

### 8.3 短信服务商

接口：

```ruby
SingiSmsLogin::SmsProviders::Base#send_code(phone:, code:, country:)
```

实现：

- `SingiSmsLogin::SmsProviders::Aliyun`
- `SingiSmsLogin::SmsProviders::Tencent`

要求：

- 出站请求走 `FinalDestination::HTTP`。
- 不关闭 TLS 校验。
- 密钥设置 `secret: true`，不下发前端。
- 按国家 profile 选择签名/模板，港澳号码可扩展不同模板。

### 8.4 Authenticator

`SingiSmsLogin::Authenticator < Auth::ManagedAuthenticator`

职责：

- `name` -> `singi_sms_login`
- `enable_setting` -> `singi_sms_login_enabled`
- `required_settings` -> 服务商凭据、签名、模板
- `register_middleware` 注册 `singi_sms_login` OmniAuth strategy
- `primary_email_verified?` -> `true`
- `match_by_email` -> `true`
- `match_by_username` -> `false`
- `can_revoke?` -> `true`
- `can_connect_existing_user?` -> 读取 `singi_sms_login_allow_connect_existing_user`
- `description_for_user` -> 脱敏手机号

### 8.5 OmniAuth strategy

`SingiSmsLogin::OmniAuthStrategy` 使用 `include OmniAuth::Strategy`。

- `request_phase`：直接访问 `/auth/singi_sms_login` 时重定向到 `/singi-sms-login`。
- `callback_phase`：
  - 从 `server_session` 读取 proof。
  - 校验签名、过期时间、站点。
  - 消费 proof，防重放。
  - 失败时 `fail!`。
- `uid`：E.164 手机号。
- `info.email`：`<e164 without +>@sms.invalid`
- `info.nickname`：基于手机号尾号的候选用户名。
- `extra.phone`：E.164 手机号。

### 8.6 Controllers

- `SignInController#show`：渲染 `/singi-sms-login` 页面。
- `CodesController#create`：
  - 参数 `phone`、`honeypot`
  - 规范化手机号
  - 限流
  - 生成并发送验证码
  - 统一返回 `success_json`
- `VerificationsController#create`：
  - 参数 `phone`、`code`
  - 校验并消费验证码
  - 写入一次性 proof
  - 返回 `{ redirect: "/auth/singi_sms_login/callback" }`
  - 错误用 `render_json_error`

不在 controller 里直接 `log_on_user`。

## 9. 国际号码

`SingiSmsLogin::CountryRegistry`：

```ruby
{
  "86" => { name: "China", pattern: /\A1[3-9]\d{9}\z/, profile: :cn },
  "852" => { name: "Hong Kong", pattern: /\A\d{8}\z/, profile: :hk },
  "853" => { name: "Macau", pattern: /\A\d{8}\z/, profile: :mo },
}
```

规则：

- 接受 `+8613800138000`、`8613800138000`、带空格/连字符输入。
- 统一规范化为 `+8613800138000`。
- 未注册区号默认拒绝。
- 新增国家只需增加注册表项、可选 profile 和测试。
- UI 区号选择器从注册表生成，首批显示 `+86`、`+852`、`+853`。

## 10. 前端与登录页行为

使用 `custom_url`，不注入 `login-wrapper`。

页面 `/singi-sms-login` 使用插件注册的 Ember 路由，通过 FormKit 和 ui-kit 组件渲染，保持与 Discourse 登录页一致的视觉风格。

页面元素：

- 第一行：区号下拉选择（默认 `+86`）和手机号输入框。
- 第二行：验证码输入框和右侧「发送验证码」按钮。
- 发送按钮点击时通过 `request-login-code` behavior transformer 接入系统内置人机验证码；未安装 captcha 插件时直接发送。
- 60 秒重发倒计时。
- 提交按钮和错误提示，429 显示 `wait_seconds`。

`custom_url` 路径不会透传 `signup=true`；当前核心只在少数 provider 消费该参数，新用户仍由回调链判定为注册，测试覆盖。

## 11. 安全要求

- 验证码 HMAC 存储，不存明文。
- 5 分钟过期，最多 5 次尝试。
- 60 秒重发限制。
- proof 一次性、短期、绑定 server session。
- 所有写操作用 POST，保留 CSRF。
- provider 密钥不下发前端。
- `description_for_user` 只显示脱敏手机号。
- 默认禁止通过输入手机号直接绑定已有账号。
- 手机号变更必须重新验证码验证。
- 出站短信请求 TLS 校验不能关闭。
- 核心门禁继续生效：邀请、审批、二步验证、封禁、SSO。

## 12. 里程碑

| 阶段 | 内容 | 完成标准 |
|---|---|---|
| M1 | 骨架、settings、i18n、标准 provider 按钮 | 按钮与 GitHub 一样出现；关闭本地登录且只剩 SMS 时自动跳转 |
| M2 | 国家注册表、手机号规范化、验证码表服务 | +86/+852/+853 单测通过；可轻松加国家 |
| M3 | 阿里云/腾讯云 adapter、限流 | 两家服务商可切换；密钥不下发前端 |
| M4 | `/singi-sms-login` 页面、code/verify、OmniAuth callback | 能完成注册和登录 |
| M5 | 绑定/解绑、审计、门禁测试 | 核心门禁全部验证 |
| M6 | RSpec/QUnit/lint、灰度上线 | 全绿并可按站点开关回滚 |

## 13. 待提供

- 阿里云 `AccessKeyId` / `AccessKeySecret` / 签名 / 模板 CODE。
- 腾讯云 `SecretId` / `SecretKey` / 签名 / 模板 ID。
- 港澳号码是否需要不同模板；如暂时没有，统一模板并通过 profile 后续扩展。

## 14. 关键参考

- `docs/developer-guides/docs/04-plugins/01-basic-plugin.md`
- `docs/developer-guides/docs/03-code-internals/17-authentication-method.md`
- `lib/auth/managed_authenticator.rb`
- `lib/auth/result.rb`
- `app/services/user_authenticator.rb`
- `app/controllers/users/omniauth_callbacks_controller.rb`
- `app/models/email_login_code.rb`
- `frontend/discourse/app/services/login.js`
- `frontend/discourse/app/routes/login.js`
- `frontend/discourse/app/models/login-method.ts`

## 15. 实施状态

- 骨架由 `bin/rake 'plugin:create[singi-sms-login]'` 生成。
- 已实现 site settings、i18n、provider 注册、国家注册表、手机号规范化、验证码表与服务、阿里云/腾讯云 adapter、限流、一次性 proof、OmniAuth strategy、controllers、服务端登录页和 RSpec 测试。
- 已验证：`bin/rspec plugins/singi-sms-login/spec --tag '~type:system'` 22 examples 全绿；`bin/lint --fix plugins/singi-sms-login` 通过。
- 已跳过：骨架自带的 Playwright 系统测试（本机未安装浏览器）；`db:dump_structure`（本机缺少 PostgreSQL 15/16 的 `pg_ctl`）。这两个检查需要在完整环境补跑。

## 16. v1.1.0 发送记录

- 新增 `singi_sms_login_deliveries` 表，记录手机号、国家代码、服务商、状态、完整错误、IP、用户 ID 和时间。
- 发码链路记录 `success`、`failed`、`rate_limited`、`invalid_phone` 四类事件。
- 新增保留期设置：永久、1 个月、3 个月、6 个月、1 年、自定义天数；每日定时任务按配置清理旧日志。
- 管理员可在 Admin → Plugins → Phone Login → Delivery logs 查看记录，支持搜索、状态/服务商/日期筛选、无限滚动和 CSV 导出。
- API 与 CSV 返回完整手机号；IP 地址仅管理员可见。
- 新增 `test` 服务商，验证码写入 Rails 日志而不发送短信，便于本地走通注册登录流程。
- CSV 导出为管理员 GET 路由，直接下载文件。

### 16.1 管理页实现要点

**路由（`config/routes.rb`）**

```ruby
scope "/admin/plugins/singi-sms-login", constraints: AdminConstraint.new do
  get "/deliveries.json" => "admin/singi_sms_login/deliveries#index"     # 精确匹配优先
  get "/deliveries/export" => "admin/singi_sms_login/deliveries#export"
  get "/deliveries" => "admin/plugins#index"                               # Ember shell，兜底
end
```

- 三条路由必须按 JSON → 特殊路径 → shell 的顺序排列，否则 Rails 的 `(.:format)` 会提前匹配 `.json` 请求到 shell controller，导致 API 数据被当成 HTML shell 返回。
- `AdminConstraint` 在路由层面做 admin session 检查；shell controller 同时有 `ensure_admin!` 双保险。
- shell 路由放在 scope **内部**，保证路由优先级高于 core 的通用 `/admin/plugins/*` catch-all。

**表格列顺序**

时间 → 手机号 → 验证码 → 状态 → 服务商 → IP → 用户 ID → 错误信息

**复制按钮**

- 使用 Discourse 内置 `<DCopyButton>` 组件（底层 `<DButton>`）。
- 不传 `@label` 即纯图标模式，自动带 `copy` → `check` 图标切换（复制成功后 3 秒恢复，图标变绿色）。
- 悬停淡入：默认 `opacity: 0`，鼠标悬停单元格时 `opacity: 1`，保持表格整洁。
- 注意：不能给 `<td>` 设 `display: flex`，会破坏 `table-cell` 布局导致列对齐错乱。需在 `<td>` 内部加 `<span class="inner">` 做 `display: inline-flex`。

**下拉筛选样式**

- 使用 Discourse 内置 `<DFilterControls>` + `<DNativeSelect>`。
- 通过 CSS 覆盖 `d-filter-controls__dropdown` 的 `height`（默认 `2.25em` 改为 `1.75rem`）和容器 padding，让筛选行更紧凑。

### 16.2 最近修复

| Commit | 内容 |
|---|---|
| `50cf150` | 路由从 scope 外移到内部，修复 Ember shell 抢占 JSON API 的问题；新增 DCopyButton；列顺序调整 |
| `7396679` | 去掉手机号脱敏，API/CSV/UI 全部返回完整号码 |
| `685d170` | DCopyButton 样式优化；删除冗余的 `clipboardCopy` import 和原生 `<button>` |
| `0f87559` | 筛选控件紧凑样式 |

验证：`bin/rspec plugins/singi-sms-login/spec --tag '~type:system'` 全绿；`bin/lint --fix plugins/singi-sms-login` 通过。