export async function sha256Hex(data) {
  const bytes = new TextEncoder().encode(data);
  const buf = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(buf))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

export function leadingZeros(hex, bits) {
  if (bits <= 0) {
    return true;
  }
  if (hex.length * 4 < bits) {
    return false;
  }

  const fullZeroChars = Math.floor(bits / 4);
  const remainingBits = bits % 4;

  for (let i = 0; i < fullZeroChars; i++) {
    if (hex[i] !== "0") {
      return false;
    }
  }

  if (remainingBits > 0) {
    const nibble = parseInt(hex[fullZeroChars], 16);
    if (nibble >= Math.pow(2, 4 - remainingBits)) {
      return false;
    }
  }

  return true;
}

export async function solvePow(prefix, bits, opts = {}) {
  const { signal, reportEvery = 500 } = opts;

  if (!window.crypto?.subtle?.digest) {
    throw new Error("Web Crypto not available");
  }
  if (!prefix || bits < 12 || bits > 24) {
    throw new Error("Invalid PoW parameters");
  }

  let nonce = 0;
  while (true) {
    if (signal?.aborted) {
      throw new DOMException("Aborted", "AbortError");
    }

    const nonceHex = nonce.toString(16).padStart(16, "0");
    const hash = await sha256Hex(`${prefix}${nonceHex}`);
    if (leadingZeros(hash, bits)) {
      return nonceHex;
    }

    nonce++;
    if (nonce % reportEvery === 0) {
      await new Promise((r) => setTimeout(r, 0));
    }
  }
}
