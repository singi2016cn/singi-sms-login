# singi-sms-login 测试说明

- 日期：2026-12-01
- 对应计划：`../plans/sms-login-plugin.md`
- 目标：覆盖验证码安全、号码规范化、短信 adapter、认证链路、登录页行为和回滚条件。

## 1. 测试命令

在 core 根目录执行：

```bash
# 插件 RSpec（跳过需要 Playwright 浏览器的骨架系统测试）
bin/rspec plugins/singi-sms-login/spec --tag '~type:system'

# 单个目录
bin/rspec plugins/singi-sms-login/spec/lib/singi_sms_login
bin/rspec plugins/singi-sms-login/spec/requests

# 骨架系统测试（需要 pnpm playwright-install）
bin/rspec plugins/singi-sms-login/spec/system

# Lint
bin/lint --fix plugins/singi-sms-login
```

手机号登录页由 Ember 路由渲染，组件测试使用 QUnit：

```bash
bin/qunit plugins/singi-sms-login/test/javascripts
```

运行 QUnit 需要先安装 Playwright Chromium：`pnpm playwright-install`。

不要直接用 `bundle exec rspec` 或 `bundle exec eslint`，项目要求使用 `bin/` 下的包装器。

## 2. 测试环境

- Discourse 开发环境可正常启动。
- 插件已通过 `bin/rake 'plugin:create[singi-sms-login]'` 初始化。
- 测试中使用短信 provider 的 fake adapter，不调用真实阿里云/腾讯云。
- `SiteSetting.singi_sms_login_enabled` 在需要时显式打开。
- 每个用例独立清理 Redis、数据库和 `server_session`。

## 3. 测试分层

| 层 | 范围 | 工具 |
|---|---|---|
| Model | 验证码表、过期、消费、并发 | RSpec |
| Service | 号码规范化、验证码生成/校验、provider 选择、proof | RSpec |
| Lib | Authenticator、OmniAuth strategy | RSpec |
| Controller/Request | code/verify/callback 完整 HTTP 流程 | RSpec request |
| Frontend | 页面字段、数据属性、跳转反馈 | Request specs |
| Lint | Ruby / JS / CSS / i18n | `bin/lint` |

## 4. 模型测试：`SingiSmsLoginCode`

### 4.1 生成

- 生成 6 位数字验证码。
- 数据库中只存 `code_hash`，不存明文。
- `code_hash` 使用 `GlobalSetting.safe_secret_key_base` 做 HMAC。
- 同手机号旧验证码被删除/作废。
- `expires_at` 等于当前时间 + `singi_sms_login_code_ttl_minutes`。

### 4.2 校验

- 正确验证码返回成功。
- 错误验证码返回失败并递增 `attempts`。
- 达到 `singi_sms_login_max_attempts` 后不再接受任何验证码。
- 已过期验证码失败。
- 已消费验证码失败。
- 比较使用 `secure_compare`。

### 4.3 消费

- 并发调用 `consume!` 只有一个成功。
- 消费后 `consumed_at` 被写入。
- 消费后再次 verify 失败。

## 5. 号码规范化测试：`SingiSmsLogin::PhoneNumber`

### 5.1 支持格式

| 输入 | 期望 |
|---|---|
| `+8613800138000` | `+8613800138000` |
| `8613800138000` | `+8613800138000` |
| `138 0013 8000` | `+8613800138000` |
| `+852 9123 4567` | `+85291234567` |
| `+853 6612 3456` | `+85366123456` |

### 5.2 拒绝格式

- 空值。
- 非数字字符过多。
- 未注册区号，例如 `+441234567890`。
- 区号存在但本地号码 pattern 不匹配，例如 `+8612345`。
- 超长号码。

### 5.3 虚拟邮箱生成

| 手机号 | email |
|---|---|
| `+8613800138000` | `8613800138000@sms.invalid` |
| `+85291234567` | `85291234567@sms.invalid` |
| `+85366123456` | `85366123456@sms.invalid` |

断言 email 不含 `+`、空格、括号或连字符。

## 6. 国家注册表测试：`SingiSmsLogin::CountryRegistry`

- 首批包含 `86`、`852`、`853`。
- 未注册区号返回 `nil` 或抛明确错误。
- 新增一个国家条目后，号码解析与 UI 区号列表自动包含该项。
- 每个国家可指定可选 `profile`，并传递给短信 adapter。

## 7. 短信 adapter 测试

### 7.1 抽象接口

- `Base#send_code` 未实现时抛 `NotImplementedError`。
- `SmsSender` 根据 `singi_sms_login_provider` 选择正确 adapter。
- 未知 provider 返回明确错误，不发起网络请求。

### 7.2 Aliyun

- 参数包含 phone、code、sign name、template code。
- 请求走 `FinalDestination::HTTP`。
- 不关闭 TLS 校验。
- 服务商返回错误时抛业务异常，不把密钥写入日志。
- 服务商超时有明确超时控制。

### 7.3 Tencent

- 参数包含 phone、code、sign name、template id。
- 请求走 `FinalDestination::HTTP`。
- 不关闭 TLS 校验。
- 错误和超时行为与 Aliyun 一致。

### 7.4 国家 profile

- `cn` 使用大陆模板。
- `hk` / `mo` 可返回不同模板；未配置时 fallback 到默认模板。
- fallback 行为有日志记录。

## 8. 限流测试

使用 `RateLimiter`：

- 同手机号 60 秒内第二次请求被拒。
- 同 IP 每小时超过阈值被拒。
- 全局短信预算超过阈值被拒。
- 触发限流时返回 429，包含 `wait_seconds`。
- 限流响应不泄露手机号是否存在。
- honeypot 有值时返回与成功相同结构，但不发送短信。

## 9. Controller / Request 测试

### 9.1 `POST /singi-sms-login-api/code`

- 合法手机号返回成功。
- 非法号码返回 422。
- 未注册区号返回 422。
- 限流返回 429。
- provider 发送失败返回 5xx 或约定错误，前端可展示通用错误。
- 不登录也能访问。
- CSRF token 无效时按核心规则拒绝。

### 9.2 `POST /singi-sms-login-api/verify`

- 正确验证码返回 redirect 到 `/auth/singi_sms_login/callback`。
- 错误验证码返回 422。
- 过期/已消费验证码返回 422。
- 重放同一 proof 失败。
- 成功时验证码被消费。
- proof 绑定当前 server session，换 session 使用失败。

### 9.3 `GET /auth/singi_sms_login/callback`

- 无 proof 时进入 OmniAuth failure。
- proof 过期时进入 failure。
- proof 有效时设置 `omniauth.auth`。
- `uid` = E.164 手机号。
- `info.email` = `<digits>@sms.invalid`。
- `extra.phone` = E.164 手机号。

## 10. Authenticator 测试

- `name` = `singi_sms_login`。
- `enable_setting` = `singi_sms_login_enabled`。
- `required_settings` 包含 provider 凭据、签名、模板。
- 缺少 required settings 时 `enabled?` 为 false。
- `primary_email_verified?` 为 true。
- `match_by_email` 为 true。
- `match_by_username` 为 false。
- `can_revoke?` 为 true。
- `can_connect_existing_user?` 跟随 site setting。
- `description_for_user` 只显示脱敏手机号，例如 `+8613****8000`。
- `after_create_account` 正确写入 `UserAssociatedAccount`。

## 11. 注册与登录链路测试

### 11.1 新用户

- callback 后进入注册补全页。
- email 预填为 `.invalid` 虚拟地址。
- username 可编辑且不违反核心规则。
- 不要求设置密码。
- 完成后用户 `active?` 为 true。
- `UserAssociatedAccount.provider_uid` 为 E.164 手机号。
- 不发送欢迎/激活邮件到 `.invalid` 地址。

### 11.2 老用户

- 已绑定手机号：验证码通过后直接登录。
- 未绑定手机号且虚拟 email 命中已有用户：按 `match_by_email` 行为关联并登录。
- 未命中任何用户：走新用户注册。

### 11.3 账号绑定

- `singi_sms_login_allow_connect_existing_user = false` 时不能绑定已有账号。
- 开启后，已登录用户可绑定手机号。
- 绑定需要短信验证码。
- 解绑后不能再用该手机号登录。
- 解绑后虚拟 email 不再自动匹配。

## 12. 核心门禁测试

必须验证插件没有绕过核心：

- `invite_only` 开启时新用户需要邀请。
- `must_approve_users` 开启时新用户进入审批。
- 被封禁用户无法登录。
- 用户开启二步验证后仍要求 2FA。
- `enforce_second_factor_on_external_auth` 生效。
- DiscourseConnect Provider 的 `sso_payload` 正常传递。
- staged user 不被当作已注册账号直接登录。
- 只读模式/staff writes only mode 行为与核心一致。

## 13. 登录页行为测试（Request）

- 本地登录开启时，SMS 按钮出现，本地表单也出现。
- 本地登录关闭时，SMS 按钮出现，本地表单消失。
- 本地登录关闭且只有 SMS 一个 provider 时，核心自动跳转到 `/singi-sms-login`。
- 关闭插件后按钮消失，`/singi-sms-login` 不可用。
- 多个 provider 时不自动跳转。
- 按钮标题来自 `singi_sms_login_button_title`。
- 按钮图标使用 `mobile-screen-button`。

## 14. 前端页面测试

- 区号选择器默认 `+86`，包含 `+852`、`+853`。
- 获取验证码后按钮进入 60 秒倒计时。
- 倒计时期间不能重复点击。
- 正确验证码提交后跳转到 callback。
- 错误验证码显示可翻译错误文案。
- 429 响应显示等待秒数。
- 网络失败显示通用错误。
- 表单错误文案不是拼接字符串。

## 15. i18n 测试

- `client.en.yml` / `client.zh_CN.yml` 包含相同 key。
- `server.en.yml` / `server.zh_CN.yml` 包含相同 key。
- 文案使用 sentence case。
- 所有用户可见字符串都走 i18n。

## 16. 多站点测试

- provider 配置从 site setting 读取，不在类定义时固定。
- 站点 A 关闭插件不影响站点 B。
- proof 不能跨站点使用。
- 短信密钥不串站。

## 17. 性能与滥用测试

- 同一手机号连续请求 100 次不会创建 100 条有效验证码记录。
- 过期验证码可被清理任务删除。
- 错误验证码不会无限增加 attempts。
- 并发 verify 只能成功一次。

## 18. 上线前验收清单

```text
[ ] bin/rspec plugins/singi-sms-login/spec --tag '~type:system' 全绿
[ ] bin/rspec plugins/singi-sms-login/spec/system 在已安装 Playwright 的环境全绿
[ ] bin/lint --fix plugins/singi-sms-login 无错误
[ ] 阿里云真实短信测试通过
[ ] 腾讯云真实短信测试通过
[ ] .invalid 地址确认无邮件投递
[ ] 关闭本地登录 + 只剩 SMS provider 自动跳转通过
[ ] 二步验证/审批/邀请门禁通过
[ ] 回滚方式确认：关闭 singi_sms_login_enabled 即可
```

## 19. 回滚验证

- 关闭 `singi_sms_login_enabled` 后：
  - 登录按钮消失。
  - `/auth/singi_sms_login/*` 不可用。
  - `/singi-sms-login` 不可用。
  - 已有用户仍可用邮箱/密码登录。
  - 已创建的 `UserAssociatedAccount` 数据保留，重新开启后可继续使用。

## 20. v1.1.0 发送记录测试

- `SingiSmsLoginDelivery`：保留期映射、永久保留、自定义天数、旧记录清理、手机号/状态/服务商筛选。
- `SingiSmsLogin::DeliveryLogger`：记录完整手机号、IP、用户 ID、错误信息和状态。
- `SingiSmsLogin::SmsSender`：`test` 服务商把验证码写入日志且不发送短信。
- `CodesController`：成功、失败、限流、非法手机号都会写入对应状态的发送记录。
- `SingiSmsLogin::Admin::DeliveriesController`：
  - 管理员可访问 JSON 列表，非管理员被拒绝。
  - 手机号、状态、服务商、日期筛选生效。
  - 游标分页按 id 倒序，返回 `has_more` 和 `next_cursor`。
  - 手机号在 API 与 CSV 中均返回完整号码。
  - CSV 导出包含完整手机号、完整错误信息、IP 和用户 ID。
- 管理页组件（QUnit）：默认请求参数、表格渲染与完整手机号、空状态、游标加载更多。
- 当前验证：
  - `bin/rspec plugins/singi-sms-login/spec --tag '~type:system'` 全绿。
  - `bin/qunit plugins/singi-sms-login/test` 全绿。
