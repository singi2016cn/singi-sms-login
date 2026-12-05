# singi-sms-login 实施计划 v1.2.1（已发布）

- 目标版本：v1.2.1（patch：文档与本地化补充）
- 工作分支：`feature-v1.2.1`
- 插件目录：`plugins/singi-sms-login`
- 日期：2026-12-05

## 1. 目标

v1.2.0 引入了三层人机验证和发送记录开关，但对应的说明文档与设置项文案没有跟上。本次补丁只补文档和本地化，不修改任何代码逻辑，确保社区发布帖和后台设置页能准确描述 v1.2.0 的行为。

## 2. 变更范围

### 2.1 设置项文案补全

`singi_sms_login_enable_delivery_logging` 在 v1.2.0 中已加入 `config/settings.yml`，但缺少服务端说明文案。本次补充：

- `config/locales/server.en.yml`
- `config/locales/server.zh_CN.yml`

文案说明关闭（默认）时不写数据库、开启时记录手机号 / 服务商 / 状态 / IP / 用户 / 网关错误，可在 **后台 → 插件 → Phone Login → 发送记录** 查看，并提示记录包含完整手机号与 IP，需符合当地隐私法规。

### 2.2 社区发布帖重写

`.agent/docs/topic.md` 按 v1.2.0 的实际能力重写：

- 明确区分「已验证」与「未验证，需要社区协助」的能力：阿里云短信、默认 PoW、RuCaptcha、`test` 服务商已验证；腾讯云短信和 discourse-captcha 模式尚未实测。
- 功能概览补充发送记录开关、人机验证、HMAC 哈希、限流等条目。
- 安装步骤改为 `containers/app.yml` → `hooks` → `after_code` 的标准写法。
- 登录流程、虚拟邮箱、设置项、限制条件统一按 v1.2.0 现状描述。

### 2.3 隐私注意事项

发送记录开启后会落库**明文验证码**（`SingiSmsLoginDelivery#code`，序列化为 `display_code`，用于后台人工核对）。这一点与「验证码只存 HMAC 哈希」并不矛盾——`SingiSmsLoginCode` 仍只存哈希，明文仅存在于可关闭的发送记录中。发布帖和 README 需要显式说明该权衡。

## 3. 涉及文件

```text
.agent/docs/topic.md                 # 社区发布帖重写
config/locales/server.en.yml         # enable_delivery_logging 说明
config/locales/server.zh_CN.yml      # enable_delivery_logging 说明
```

## 4. 验证状态

- 仅改动 Markdown 与 YAML 文案，无 Ruby/JS 逻辑变更。
- `bin/lint plugins/singi-sms-login`：73 files inspected, no offenses detected；all lints passed。
- 现有测试无需调整。

## 5. 发布

- [x] 补充 `singi_sms_login_enable_delivery_logging` 的 en / zh_CN 文案。
- [x] 重写 `.agent/docs/topic.md` 的 v1.2.0 功能说明与测试状态。
- [x] 合并 `feature-v1.2.1` 到 `main`、打 `v1.2.1` tag、删除分支。
- [x] 推送 `main` 与 `v1.2.1` tag 到 `origin`。
- [x] 本文档补录为 `sms-login-plugin-v1.2.1.md`。

## 6. 遗留

- `README.md` / `README.zh_CN.md` 的版本号与功能说明仍停留在 v1.1.0，缺少三层人机验证与发送记录开关。该项在 v1.2.2 中处理。