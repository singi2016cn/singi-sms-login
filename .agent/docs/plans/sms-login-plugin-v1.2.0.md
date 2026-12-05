# singi-sms-login 实施计划 v1.2.0（已发布）

- 目标版本：v1.2.0（minor：新增发码人机验证）
- 工作分支：`feature-v1.2.0`
- 插件目录：`plugins/singi-sms-login`
- 日期：2026-12-05

## 1. 目标

给 `/singi-sms-login-api/code` 发码接口增加可配置的人机验证，降低短信轰炸风险。默认无感：优先用浏览器本地 PoW，失败时按配置降级到现有 Discourse 验证码插件或 RuCaptcha，管理员也可以强制指定某一种或完全关闭。

## 2. 模式与降级策略

| `singi_sms_login_captcha_mode` | 行为 |
| --- | --- |
| `pow_auto`（默认） | 前端求解 PoW；失败后按 `singi_sms_login_captcha_fallback` 降级 |
| `pow_only` | 只接受有效 PoW proof，其余请求一律拒绝 |
| `rucaptcha` | 强制图形验证码（gem 由插件自动安装） |
| `discourse_captcha` | 强制 discourse-captcha 插件（hCaptcha / reCAPTCHA v2/v3） |
| `none` | 不验证（仅用于测试或可信内网） |

`singi_sms_login_captcha_fallback`：`auto`（先 discourse-captcha，再 RuCaptcha）、`rucaptcha`、`discourse`、`none`。该设置需要下发前端，所以是 `client: true`。

## 3. 实现要点

### 3.1 PoW

- `GET /singi-sms-login-api/pow/challenge` 签发随机 prefix，Redis 存 `{ bits, issued_at, ttl }`。
- 难度由 `singi_sms_login_pow_bits` 控制，范围 12–24；挑战有效期 `singi_sms_login_pow_ttl_seconds`。
- 浏览器 `assets/javascripts/discourse/lib/pow-solver.js` 用 Web Crypto 穷举 nonce，使 `sha256(prefix + nonce)` 前导零位数达标。
- 服务端 `PowCaptcha.verify` 校验后**立即删除** Redis key，防重放。
- 前端求解期间发送按钮禁用并显示“Verifying...”。

### 3.2 discourse-captcha 降级

- 前端复用核心 behavior transformer `request-login-code`；token 由 discourse-captcha 插件写入 `server_session`，**不在发码请求体里**。
- 服务端 `CaptchaHelper.verify_discourse_captcha` 读取同一 `server_session` 的 token（`hcaptcha_token` / `recaptcha_token` / `recaptcha_v3_token`），调用 discourse-captcha provider 的 `fetch_captcha_token` → `send_captcha_verification` → `validate_captcha_response` 完成 siteverify；v3 的 action/score 校验也由 provider 完成。
- 未安装 discourse-captcha、provider 为 `none`、密钥不全、token 缺失或校验失败时拒绝发码。
- provider 检测只认 `hcaptcha` / `recaptcha_v2` / `recaptcha_v3` 及其真实 setting 名，不再使用不存在的 `recaptcha_site_key` / `turnstile`。

### 3.3 rucaptcha gem

- 插件在 `plugin.rb` 中通过 `gem "rb_sys", "0.9.105"` + `gem "rucaptcha", "3.4.0"` 声明依赖；Discourse 插件机制自动安装到 `plugins/singi-sms-login/gems/<ruby>` 并加载（gem DSL 只接受精确版本）。
- gem 自带的 Engine 提供 `/rucaptcha`（JPEG 图片），并用 `_rucaptcha_session_id` cookie + gem cache 关联答案；前端直接 `<img src="/rucaptcha?t=...">`，刷新时换 timestamp 防缓存。
- UI 用 `DModal` 承载图形验证码：点击「发送验证码」后弹出图片、输入框和确认按钮；确认通过后关闭弹框并发送短信码。短信码输入框保持独立的 6 位校验，弹框内答案按 `singi_sms_login_rucaptcha_length` 校验。
- 弹框必须走 DModal 的非 inline 渲染路径（挂到全局 `.modal-container`）：`.d-modal` 是 `position: fixed` 且未设 `left`，只有挂到页面根级容器时其静态位置才从 x=0 起、配合 `margin: 0 auto` 实现屏幕居中；若用 `@inline` 原地渲染在 `.login-left-side` 卡片内，fixed 盒子会从卡片左缘向右溢出，导致弹框整体偏右。
- 服务端 `CaptchaHelper.verify_rucaptcha` 调用 controller 的 `verify_rucaptcha?(nil, captcha: answer)`，答案取自 `rucaptcha_code`；gem 会一次性消费挑战并处理过期与大小写。
- `singi_sms_login_rucaptcha_length` 在 `after_initialize` 中写入 `RuCaptcha.config.length`；gem 不支持字符集配置，所以没有 type 设置。
- gem 或 helper 不可用时明确返回 `captcha_unavailable`，拒绝发码。

### 3.4 审计与错误

- 验证失败写一条 `captcha_failed` 发送记录，包含手机号、国家码、IP。
- 新增服务端错误：`pow_invalid`、`captcha_invalid`、`rucaptcha_invalid`、`captcha_unavailable`。
- 新增客户端文案：`captcha.pow_solving`、图形验证码输入/刷新等。

## 4. 涉及文件

```text
app/controllers/singi_sms_login/codes_controller.rb       # before_action 传入 server_session/controller
app/controllers/singi_sms_login/pow_controller.rb          # 挑战签发
lib/singi_sms_login/pow_captcha.rb                         # Redis 挑战 + 校验
lib/singi_sms_login/captcha_helper.rb                      # 模式分发与服务端校验
plugin.rb                                                  # gem 依赖 + rucaptcha 配置
assets/javascripts/discourse/lib/pow-solver.js             # Web Crypto 求解
assets/javascripts/discourse/components/singi-sms-login-form.gjs  # 求解/降级/图形验证码 UI
config/routes.rb                                           # pow/challenge
config/settings.yml                                        # 验证码相关设置项
config/locales/{client,server}.{en,zh_CN}.yml
app/models/singi_sms_login_delivery.rb                     # 新增 captcha_failed 状态
.rubocop.yml                                               # 忽略自动安装 gem 的第三方源码
spec/lib/singi_sms_login/{pow_captcha,captcha_helper}_spec.rb
test/javascripts/components/singi-sms-login-form-captcha-test.gjs  # 弹框用例挂载 ModalContainer
test/javascripts/unit/lib/pow-solver-test.js
```

## 5. 验证状态

- `bin/lint --fix plugins/singi-sms-login`：通过（插件 `.rubocop.yml` 对自动安装的 gem 源码关闭 frozen string literal 检查）。
- `bin/rspec plugins/singi-sms-login/spec --tag '~type:system'`：83 examples，0 failures。
- `bin/qunit --standalone plugins/singi-sms-login/test`：42 tests，0 failures。非 standalone 模式本机浏览器连接超时，属于环境问题。
- `bin/system_rspec plugins/singi-sms-login/spec/system`：19 examples，0 failures。
- rucaptcha gem 由插件机制自动安装（`gems/4.0.10/gems/rucaptcha-3.4.0-*`）；`/rucaptcha` 由 gem Engine 提供，答案经 `_rucaptcha_session_id` cookie + `RuCaptcha.cache` 关联。
- 已对照 gem 3.4.0 源码核对集成 API：`verify_rucaptcha?(_resource = nil, opts = {})`，答案走 `opts[:captcha]`；`ActionController::Base` 通过 `on_load(:action_controller)` 自动 include `ControllerHelpers`；`length` 合法区间 3..7 与 `singi_sms_login_rucaptcha_length` 的 min/max 一致。

## 6. 发布

- [x] 更新 `.agent/docs/topic.md` 的 v1.2.0 功能说明。
- [x] 修复验证码弹框偏右：移除 `@inline`，改用全局模态框容器渲染，屏幕居中。
- [x] 合并 `feature-v1.2.0` 到 `main`、打 `v1.2.0` tag、删除分支。
- [x] 本文档重命名为 `sms-login-plugin-v1.2.0.md`，状态改为已发布。
