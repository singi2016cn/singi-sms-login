# singi-sms-login 实施计划 v1.2.2（已发布）

- 目标版本：v1.2.2（patch：README 同步与 plans 补录）
- 工作分支：`feature-v1.2.2`
- 插件目录：`plugins/singi-sms-login`
- 日期：2026-12-05

## 1. 目标

收尾 v1.2.1 遗留的文档缺口：`README.md` / `README.zh_CN.md` 仍停留在 v1.1.0，没有描述 v1.2.0 引入的三层人机验证和发送记录开关；`plugin.rb` 版本号也还停在 1.2.0。本次补丁只改文档与版本号，不动任何运行逻辑。

## 2. 变更范围

### 2.1 版本号同步

- `plugin.rb`：`# version:` 从 `1.2.0` 更新为 `1.2.2`。
- `README.md` / `README.zh_CN.md`：版本行从 `1.1.0` 更新为 `1.2.2`。

### 2.2 README 功能与设置同步

英文与中文 README 同步补充 v1.2.x 实际能力：

- 功能列表：将「安装验证码插件时自动接入 Discourse 内置验证码」改为可配置的三层人机验证（默认无感 PoW，降级到 discourse-captcha 或内置 RuCaptcha）。
- 发送记录：从「管理员可查看」改为「可选、默认关闭」。
- 设置项表格：补 `singi_sms_login_enable_delivery_logging`、`singi_sms_login_captcha_mode`、`singi_sms_login_captcha_fallback`、`singi_sms_login_pow_bits`、`singi_sms_login_pow_ttl_seconds`、`singi_sms_login_rucaptcha_length`。
- 使用注意事项：明确「验证码在 `SingiSmsLoginCode` 中只存 HMAC 哈希」与「开启发送记录后会额外保存明文验证码用于排查」这一权衡；补充发码接口受人机验证保护。
- 文档路径：把已不存在的 `.agent/docs/tests/`、`.agent/docs/topics/` 改为按版本留存的 `.agent/docs/plans/sms-login-plugin-vX.Y.Z.md` 与 `.agent/docs/topic.md`。

### 2.3 plans 补录

新增 `.agent/docs/plans/sms-login-plugin-v1.2.1.md`，记录 v1.2.1 的文档与本地化变更，并把「README 未同步」列为遗留项，指向本次 v1.2.2。

## 3. 涉及文件

```text
plugin.rb                                  # version 1.2.0 -> 1.2.2
README.md                                  # 版本、功能、设置项、注意事项、文档路径
README.zh_CN.md                            # 同上
.agent/docs/plans/sms-login-plugin-v1.2.1.md  # 补录 v1.2.1 计划
.agent/docs/plans/sms-login-plugin-v1.2.2.md  # 本文档
```

## 4. 验证状态

- `bin/lint plugins/singi-sms-login`：73 files inspected, no offenses detected；all lints passed。
  - 期间 stree 曾报 `plugin.rb` 格式不符，原因是文件末尾缺少换行符（v1.2.0 遗留），已补上。
- `bin/rspec plugins/singi-sms-login/spec --tag '~type:system'`：83 examples, 0 failures。
- 仅文档、YAML 与版本号注释改动，无逻辑变更，QUnit 无需重跑。

## 5. 发布

- [x] 更新 `plugin.rb`、`README.md`、`README.zh_CN.md` 版本号为 `1.2.2`。
- [x] 同步中英文 README 的功能列表、设置项表格、使用注意事项、文档路径。
- [x] 补录 `sms-login-plugin-v1.2.1.md`。
- [x] 合并 `feature-v1.2.2` 到 `main`、打 `v1.2.2` tag、删除分支。
- [x] 推送 `main` 与 `v1.2.2` tag 到 `origin`。