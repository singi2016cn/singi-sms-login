import { setupTest } from "ember-qunit";
import { module, test } from "qunit";
import {
  leadingZeros,
  sha256Hex,
  solvePow,
} from "discourse/plugins/singi-sms-login/discourse/lib/pow-solver";

module("Unit | Lib | pow-solver", function (hooks) {
  setupTest(hooks);

  test("sha256Hex returns a 64 character lowercase hex digest", async function (assert) {
    const digest = await sha256Hex("abc");
    assert.strictEqual(
      digest,
      "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
      "matches the known SHA-256 digest of abc"
    );
  });

  test("leadingZeros accepts a hash with enough zero bits", function (assert) {
    assert.true(
      leadingZeros("0000abcdef", 16),
      "four zero nibbles satisfy 16 bits"
    );
    assert.true(
      leadingZeros("0000abcdef", 13),
      "partial nibble also satisfies 13 bits"
    );
  });

  test("leadingZeros rejects a hash without enough zero bits", function (assert) {
    assert.false(
      leadingZeros("0001abcdef", 16),
      "fourth nibble breaks 16 bits"
    );
    assert.false(
      leadingZeros("0008abcdef", 13),
      "high bit of fourth nibble breaks 13 bits"
    );
  });

  test("leadingZeros treats zero bits as always valid", function (assert) {
    assert.true(leadingZeros("abcdef0123456789", 0), "no work is required");
  });

  test("solvePow returns a nonce whose hash satisfies the difficulty", async function (assert) {
    const prefix = "deadbeefcafebabe";
    const bits = 12;
    const nonce = await solvePow(prefix, bits);

    assert.strictEqual(nonce.length, 16, "nonce is a 16 character hex string");

    const hash = await sha256Hex(`${prefix}${nonce}`);
    assert.true(
      leadingZeros(hash, bits),
      `hash ${hash} satisfies ${bits} leading zero bits`
    );
  });

  test("solvePow rejects invalid parameters", async function (assert) {
    await assert.rejects(solvePow("", 12), "empty prefix is rejected");
    await assert.rejects(
      solvePow("abcd", 4),
      "difficulty below 12 is rejected"
    );
    await assert.rejects(
      solvePow("abcd", 40),
      "difficulty above 24 is rejected"
    );
  });
});
