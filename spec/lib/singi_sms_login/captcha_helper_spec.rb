# frozen_string_literal: true

require "rails_helper"

RSpec.describe SingiSmsLogin::CaptchaHelper do
  let(:helper) { described_class }

  describe ".verify" do
    context "when captcha_mode is none" do
      before { SiteSetting.stubs(:singi_sms_login_captcha_mode).returns("none") }

      it "直接放行" do
        expect(helper.verify({})).to be_pass
      end
    end

    context "when captcha_mode is pow_only" do
      before { SiteSetting.stubs(:singi_sms_login_captcha_mode).returns("pow_only") }

      it "有效 PoW 通过" do
        challenge = SingiSmsLogin::PowCaptcha.issue_challenge(bits: 12, ttl: 300)
        nonce = brute_nonce(challenge.prefix, 12)

        result = helper.verify(pow_prefix: challenge.prefix, pow_nonce: nonce)
        expect(result).to be_pass
        expect(result.mode).to eq("pow")
      end

      it "缺参数 → 拒绝" do
        result = helper.verify({})
        expect(result).not_to be_pass
      end
    end

    context "when captcha_mode is pow_auto" do
      before do
        SiteSetting.stubs(:singi_sms_login_captcha_mode).returns("pow_auto")
        SiteSetting.stubs(:singi_sms_login_captcha_fallback).returns("auto")
      end

      it "优先 PoW" do
        challenge = SingiSmsLogin::PowCaptcha.issue_challenge(bits: 12, ttl: 300)
        nonce = brute_nonce(challenge.prefix, 12)
        result = helper.verify(pow_prefix: challenge.prefix, pow_nonce: nonce)
        expect(result).to be_pass
        expect(result.mode).to eq("pow")
      end

      it "PoW 失败 → 调用 fallback" do
        allow(helper).to receive(:try_fallback).and_return(
          described_class::Result.new(pass: true, mode: "rucaptcha"),
        )

        result = helper.verify(pow_prefix: "deadbeef" * 2, pow_nonce: "0" * 16)
        expect(result).to be_pass
        expect(result.mode).to eq("rucaptcha")
      end
    end

    context "when captcha_mode is rucaptcha" do
      let(:controller) { Object.new }

      before do
        SiteSetting.stubs(:singi_sms_login_captcha_mode).returns("rucaptcha")
        controller.define_singleton_method(:verify_rucaptcha?) do |_resource = nil, opts = {}|
          opts[:captcha] == "1234"
        end
      end

      it "缺参数 → 拒绝" do
        result = helper.verify({}, controller: controller)
        expect(result).not_to be_pass
        expect(result.mode).to eq("rucaptcha")
      end

      it "gem 校验通过 → 放行" do
        result = helper.verify({ rucaptcha_code: "1234" }, controller: controller)
        expect(result).to be_pass
        expect(result.mode).to eq("rucaptcha")
      end

      it "gem 校验失败 → 拒绝" do
        result = helper.verify({ rucaptcha_code: "9999" }, controller: controller)
        expect(result).not_to be_pass
      end
    end

    context "when captcha_mode is discourse_captcha" do
      let(:server_session) { Object.new }
      let(:provider) do
        instance_double(
          "DiscourseCaptcha::CaptchaProvider",
          fetch_captcha_token: "token",
          send_captcha_verification: :response,
          validate_captcha_response: true,
        )
      end

      before do
        SiteSetting.stubs(:singi_sms_login_captcha_mode).returns("discourse_captcha")
        allow(helper).to receive(:discourse_captcha_provider).and_return(provider)
      end

      it "消费 server_session 中的 token 并执行 siteverify 校验" do
        result = helper.verify({}, server_session: server_session)

        expect(result).to be_pass
        expect(result.mode).to eq("discourse")
        expect(provider).to have_received(:fetch_captcha_token).with(server_session)
        expect(provider).to have_received(:validate_captcha_response).with(:response)
      end

      it "没有 token 时拒绝" do
        allow(provider).to receive(:fetch_captcha_token).with(server_session).and_return(nil)

        expect(helper.verify({}, server_session: server_session)).not_to be_pass
      end

      it "provider 未配置时拒绝" do
        allow(helper).to receive(:discourse_captcha_provider).and_return(nil)

        expect(helper.verify({}, server_session: server_session)).not_to be_pass
      end
    end
  end

  describe ".discourse_captcha_enabled?" do
    it "未启用 → false" do
      SiteSetting.stubs(:discourse_captcha_enabled).returns(false)
      expect(helper.discourse_captcha_enabled?).to be false
    end

    it "provider 为 none → false" do
      SiteSetting.stubs(:discourse_captcha_enabled).returns(true)
      SiteSetting.stubs(:discourse_captcha_provider).returns("none")
      expect(helper.discourse_captcha_enabled?).to be false
    end
  end

  describe ".discourse_captcha_provider" do
    it "密钥齐全时返回已配置的 provider" do
      skip "discourse-captcha plugin not loaded" unless defined?(DiscourseCaptcha::HcaptchaProvider)

      SiteSetting.stubs(:discourse_captcha_enabled).returns(true)
      SiteSetting.stubs(:discourse_captcha_provider).returns("hcaptcha")
      SiteSetting.stubs(:hcaptcha_site_key).returns("site-key")
      SiteSetting.stubs(:hcaptcha_secret_key).returns("secret-key")

      expect(helper.discourse_captcha_provider).to be_a(DiscourseCaptcha::HcaptchaProvider)
    end
  end

  def brute_nonce(prefix, bits)
    max = [2**(bits + 3), 10_000_000].min
    (0..max).each do |n|
      nonce = n.to_s(16).rjust(16, "0")
      hash = SingiSmsLogin::PowCaptcha.sha256_hex("#{prefix}#{nonce}")
      return nonce if SingiSmsLogin::PowCaptcha.leading_zeros?(hash, bits)
    end
    raise "nonce not found within #{max} iterations (bits=#{bits})"
  end
end
