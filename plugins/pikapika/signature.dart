// HMAC-SHA-256 for authorized client requests (RFC 2104, FIPS 180-4).
// SDK 1.24's digest bridge accepts UTF-8 text only. The inner digest and
// key pads are bytes. Do not transcode them or send the key to a service.
int rotate(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;

List digest(List input) {
  const constants = [
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];
  final state = [
    0x6a09e667,
    0xbb67ae85,
    0x3c6ef372,
    0xa54ff53a,
    0x510e527f,
    0x9b05688c,
    0x1f83d9ab,
    0x5be0cd19,
  ];
  final bytes = [...input, 128];
  while (bytes.length % 64 != 56) {
    bytes.add(0);
  }
  for (var shift = 56; shift >= 0; shift -= 8) {
    bytes.add(((input.length * 8) >> shift) & 255);
  }
  for (var offset = 0; offset < bytes.length; offset += 64) {
    final words = <int>[];
    for (var j = offset; j < offset + 64; j += 4) {
      words.add(
        (bytes[j] << 24) |
            (bytes[j + 1] << 16) |
            (bytes[j + 2] << 8) |
            bytes[j + 3],
      );
    }
    for (var j = 16; j < 64; j++) {
      final x = words[j - 15], y = words[j - 2];
      final s0 = rotate(x, 7) ^ rotate(x, 18) ^ (x >> 3);
      final s1 = rotate(y, 17) ^ rotate(y, 19) ^ (y >> 10);
      words.add((words[j - 16] + s0 + words[j - 7] + s1) & 0xffffffff);
    }
    var a = state[0], b = state[1], c = state[2], d = state[3];
    var e = state[4], f = state[5], g = state[6], h = state[7];
    for (var j = 0; j < 64; j++) {
      final big1 = rotate(e, 6) ^ rotate(e, 11) ^ rotate(e, 25);
      final big0 = rotate(a, 2) ^ rotate(a, 13) ^ rotate(a, 22);
      final t = h + big1 + ((e & f) ^ ((~e) & g)) + constants[j] + words[j];
      final u = big0 + ((a & b) ^ (a & c) ^ (b & c));
      h = g;
      g = f;
      f = e;
      e = (d + t) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (t + u) & 0xffffffff;
    }
    final block = [a, b, c, d, e, f, g, h];
    for (var j = 0; j < 8; j++) {
      state[j] = (state[j] + block[j]) & 0xffffffff;
    }
  }
  final output = <int>[];
  for (final word in state) {
    for (var shift = 24; shift >= 0; shift -= 8) {
      output.add((word >> shift) & 255);
    }
  }
  return output;
}

String signedRequest(String secret, String message) {
  final bytes = utf8.encode(secret);
  final key = bytes.length > 64 ? digest(bytes) : bytes;
  final outer = <int>[], inner = <int>[];
  for (var i = 0; i < 64; i++) {
    final b = i < key.length ? key[i] : 0;
    outer.add(b ^ 92);
    inner.add(b ^ 54);
  }
  final result = digest([
    ...outer,
    ...digest([...inner, ...utf8.encode(message)]),
  ]);
  return result.map((n) => n.toRadixString(16).padLeft(2, '0')).join();
}
