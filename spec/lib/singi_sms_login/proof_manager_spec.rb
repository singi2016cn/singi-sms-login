# frozen_string_literal: true

RSpec.describe SingiSmsLogin::ProofManager do
  let(:store) { {} }
  let(:server_session) do
    store = self.store
    Class
      .new do
        define_method(:set) { |key, value, expires:| store[key] = value }
        define_method(:[]) { |key| store[key] }
        define_method(:delete) { |key| store.delete(key).nil? ? 0 : 1 }
      end
      .new
  end

  describe ".issue and .consume" do
    it "consumes a valid proof exactly once" do
      described_class.issue(server_session, phone: "+8613800138000")

      expect(described_class.consume(server_session)).to eq("+8613800138000")
      expect(described_class.consume(server_session)).to eq(nil)
    end

    it "rejects tampered proofs" do
      described_class.issue(server_session, phone: "+8613800138000")
      store[described_class::KEY]["phone"] = "+85291234567"

      expect(described_class.consume(server_session)).to eq(nil)
    end
  end
end
