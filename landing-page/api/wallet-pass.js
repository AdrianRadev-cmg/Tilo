/**
 * Tilo Quick Cheat-Sheet Apple Wallet pass.
 *
 * Vercel Root Directory for tilotravel.app is `landing-page/`, so this file
 * is served at https://tilotravel.app/api/wallet-pass.
 *
 * Required env vars to sign a real .pkpass:
 *   APPLE_PASS_TYPE_ID
 *   APPLE_TEAM_ID
 *   APPLE_PASS_CERT_BASE64
 *   APPLE_PASS_CERT_PASSWORD
 *   APPLE_WWDR_CERT_BASE64
 *
 * When any of those are missing, the handler returns HTTP 501:
 *   { configured: false, reason: "Apple Pass Type ID certificate not yet configured" }
 */

const crypto = require("crypto");
const fs = require("fs");
const os = require("os");
const path = require("path");
const zlib = require("zlib");
const { execFileSync } = require("child_process");

const UNCONFIGURED_REASON = "Apple Pass Type ID certificate not yet configured";

const DENOMINATIONS = {
  USD: [1, 5, 10, 20, 50, 100],
  EUR: [5, 10, 20, 50, 100, 200],
  GBP: [5, 10, 20, 50],
  JPY: [1000, 2000, 5000, 10000],
  THB: [20, 50, 100, 500, 1000],
  VND: [10000, 20000, 50000, 100000, 200000, 500000],
  SGD: [2, 5, 10, 50, 100],
  HKD: [10, 20, 50, 100, 500, 1000],
  AUD: [5, 10, 20, 50, 100],
  CAD: [5, 10, 20, 50, 100],
  CHF: [10, 20, 50, 100, 200, 1000],
  NZD: [5, 10, 20, 50, 100],
  KRW: [1000, 5000, 10000, 50000],
  TWD: [100, 200, 500, 1000, 2000],
  MYR: [1, 5, 10, 20, 50, 100],
  IDR: [2000, 5000, 10000, 20000, 50000, 100000],
  PHP: [20, 50, 100, 200, 500, 1000],
  INR: [10, 20, 50, 100, 200, 500],
  AED: [5, 10, 20, 50, 100, 200],
  SAR: [5, 10, 50, 100, 500],
  TRY: [5, 10, 20, 50, 100, 200],
  MXN: [20, 50, 100, 200, 500, 1000],
  BRL: [2, 5, 10, 20, 50, 100],
  PLN: [10, 20, 50, 100, 200, 500],
  CZK: [100, 200, 500, 1000, 2000, 5000],
  HUF: [500, 1000, 2000, 5000, 10000, 20000],
  SEK: [20, 50, 100, 200, 500, 1000],
  NOK: [50, 100, 200, 500, 1000],
  DKK: [50, 100, 200, 500, 1000],
  ISK: [500, 1000, 2000, 5000, 10000],
  ZAR: [10, 20, 50, 100, 200],
  MAD: [20, 50, 100, 200],
  EGP: [5, 10, 20, 50, 100, 200],
  COP: [2000, 5000, 10000, 20000, 50000, 100000],
  PEN: [10, 20, 50, 100, 200],
  CLP: [1000, 2000, 5000, 10000, 20000],
  ARS: [200, 500, 1000, 2000, 10000, 20000],
  CNY: [1, 5, 10, 20, 50, 100],
  ILS: [20, 50, 100, 200],
  QAR: [1, 5, 10, 50, 100, 500],
};

function setCORS(res) {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Accept");
}

function signingConfig() {
  const passTypeId = process.env.APPLE_PASS_TYPE_ID;
  const teamId = process.env.APPLE_TEAM_ID;
  const certBase64 = process.env.APPLE_PASS_CERT_BASE64;
  const certPassword = process.env.APPLE_PASS_CERT_PASSWORD;
  const wwdrBase64 = process.env.APPLE_WWDR_CERT_BASE64;

  if (!passTypeId || !teamId || !certBase64 || !certPassword || !wwdrBase64) {
    return null;
  }

  return { passTypeId, teamId, certBase64, certPassword, wwdrBase64 };
}

function normaliseCode(value) {
  if (typeof value !== "string") return "";
  return value.trim().toUpperCase().replace(/[^A-Z]/g, "").slice(0, 3);
}

function parseRate(value) {
  const numeric = typeof value === "number" ? value : Number(value);
  return Number.isFinite(numeric) && numeric > 0 ? numeric : null;
}

function parseDenominations(raw, fromCode) {
  if (typeof raw === "string" && raw.trim()) {
    const parsed = raw
      .split(",")
      .map((part) => Number(part.trim()))
      .filter((value) => Number.isFinite(value) && value > 0);
    if (parsed.length) return parsed.slice(0, 6);
  }
  return DENOMINATIONS[fromCode] || [5, 10, 20, 50, 100];
}

function formatAmount(value) {
  return new Intl.NumberFormat("en-GB", {
    maximumFractionDigits: value % 1 === 0 ? 0 : 2,
  }).format(value);
}

function crc32(buffer) {
  let crc = 0xffffffff;
  for (let i = 0; i < buffer.length; i += 1) {
    crc ^= buffer[i];
    for (let j = 0; j < 8; j += 1) {
      const mask = -(crc & 1);
      crc = (crc >>> 1) ^ (0xedb88320 & mask);
    }
  }
  return (crc ^ 0xffffffff) >>> 0;
}

function pngChunk(type, data) {
  const typeBuffer = Buffer.from(type, "ascii");
  const length = Buffer.alloc(4);
  length.writeUInt32BE(data.length, 0);
  const crc = Buffer.alloc(4);
  crc.writeUInt32BE(crc32(Buffer.concat([typeBuffer, data])), 0);
  return Buffer.concat([length, typeBuffer, data, crc]);
}

function encodePNG(width, height, paint) {
  const raw = Buffer.alloc((width * 4 + 1) * height);
  for (let y = 0; y < height; y += 1) {
    const rowStart = y * (width * 4 + 1);
    raw[rowStart] = 0;
    for (let x = 0; x < width; x += 1) {
      const [r, g, b, a] = paint(x, y, width, height);
      const offset = rowStart + 1 + x * 4;
      raw[offset] = r;
      raw[offset + 1] = g;
      raw[offset + 2] = b;
      raw[offset + 3] = a;
    }
  }

  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(width, 0);
  ihdr.writeUInt32BE(height, 4);
  ihdr[8] = 8;
  ihdr[9] = 6;
  ihdr[10] = 0;
  ihdr[11] = 0;
  ihdr[12] = 0;

  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    pngChunk("IHDR", ihdr),
    pngChunk("IDAT", zlib.deflateSync(raw)),
    pngChunk("IEND", Buffer.alloc(0)),
  ]);
}

function paintIcon(x, y, width, height) {
  const nx = (x + 0.5) / width;
  const ny = (y + 0.5) / height;
  const dx = nx - 0.5;
  const dy = ny - 0.5;
  if (dx * dx + dy * dy > 0.23) {
    return [0, 0, 0, 0];
  }
  const inNote = nx > 0.22 && nx < 0.78 && ny > 0.34 && ny < 0.66;
  if (inNote) {
    return [247, 244, 238, 255];
  }
  return [92, 57, 191, 255];
}

function paintLogo(x, y, width, height) {
  const nx = (x + 0.5) / width;
  const ny = (y + 0.5) / height;
  if (ny < 0.18 || ny > 0.82) {
    return [0, 0, 0, 0];
  }
  if (nx > 0.04 && nx < 0.18) {
    return [247, 244, 238, 255];
  }
  return [0, 0, 0, 0];
}

function passImageName(base, scale) {
  if (scale === 1) return `${base}.png`;
  return `${base}${String.fromCharCode(64)}${scale}x.png`;
}

function zipStore(files) {
  const localParts = [];
  const centralParts = [];
  let offset = 0;

  for (const file of files) {
    const name = Buffer.from(file.name, "utf8");
    const data = file.data;
    const crc = crc32(data);
    const local = Buffer.alloc(30);
    local.writeUInt32LE(0x04034b50, 0);
    local.writeUInt16LE(20, 4);
    local.writeUInt16LE(0, 6);
    local.writeUInt16LE(0, 8);
    local.writeUInt16LE(0, 10);
    local.writeUInt16LE(0, 12);
    local.writeUInt32LE(crc, 14);
    local.writeUInt32LE(data.length, 18);
    local.writeUInt32LE(data.length, 22);
    local.writeUInt16LE(name.length, 26);
    local.writeUInt16LE(0, 28);

    const central = Buffer.alloc(46);
    central.writeUInt32LE(0x02014b50, 0);
    central.writeUInt16LE(20, 4);
    central.writeUInt16LE(20, 6);
    central.writeUInt16LE(0, 8);
    central.writeUInt16LE(0, 10);
    central.writeUInt16LE(0, 12);
    central.writeUInt16LE(0, 14);
    central.writeUInt32LE(crc, 16);
    central.writeUInt32LE(data.length, 20);
    central.writeUInt32LE(data.length, 24);
    central.writeUInt16LE(name.length, 28);
    central.writeUInt16LE(0, 30);
    central.writeUInt16LE(0, 32);
    central.writeUInt16LE(0, 34);
    central.writeUInt16LE(0, 36);
    central.writeUInt32LE(0, 38);
    central.writeUInt32LE(offset, 42);

    localParts.push(local, name, data);
    centralParts.push(central, name);
    offset += local.length + name.length + data.length;
  }

  const centralDirectory = Buffer.concat(centralParts);
  const end = Buffer.alloc(22);
  end.writeUInt32LE(0x06054b50, 0);
  end.writeUInt16LE(0, 4);
  end.writeUInt16LE(0, 6);
  end.writeUInt16LE(files.length, 8);
  end.writeUInt16LE(files.length, 10);
  end.writeUInt32LE(centralDirectory.length, 12);
  end.writeUInt32LE(offset, 16);
  end.writeUInt16LE(0, 20);

  return Buffer.concat([...localParts, centralDirectory, end]);
}

function sha1(buffer) {
  return crypto.createHash("sha1").update(buffer).digest("hex");
}

function decodeCertBuffer(base64) {
  return Buffer.from(String(base64).replace(/\s+/g, ""), "base64");
}

function signManifest(manifestBuffer, config, workDir) {
  const p12Path = path.join(workDir, "pass.p12");
  const wwdrPath = path.join(workDir, "wwdr.cer");
  const certPath = path.join(workDir, "cert.pem");
  const keyPath = path.join(workDir, "key.pem");
  const wwdrPemPath = path.join(workDir, "wwdr.pem");
  const manifestPath = path.join(workDir, "manifest.json");
  const signaturePath = path.join(workDir, "signature");

  fs.writeFileSync(p12Path, decodeCertBuffer(config.certBase64));
  fs.writeFileSync(wwdrPath, decodeCertBuffer(config.wwdrBase64));
  fs.writeFileSync(manifestPath, manifestBuffer);

  const password = config.certPassword;
  const pkcs12Base = ["pkcs12", "-in", p12Path, "-passin", `pass:${password}`];

  try {
    execFileSync("openssl", [...pkcs12Base, "-clcerts", "-nokeys", "-out", certPath], {
      stdio: "pipe",
    });
  } catch (error) {
    execFileSync("openssl", [...pkcs12Base, "-legacy", "-clcerts", "-nokeys", "-out", certPath], {
      stdio: "pipe",
    });
  }

  try {
    execFileSync("openssl", [...pkcs12Base, "-nocerts", "-nodes", "-out", keyPath], {
      stdio: "pipe",
    });
  } catch (error) {
    execFileSync("openssl", [...pkcs12Base, "-legacy", "-nocerts", "-nodes", "-out", keyPath], {
      stdio: "pipe",
    });
  }

  try {
    execFileSync("openssl", ["x509", "-inform", "DER", "-in", wwdrPath, "-out", wwdrPemPath], {
      stdio: "pipe",
    });
  } catch (error) {
    fs.writeFileSync(wwdrPemPath, decodeCertBuffer(config.wwdrBase64));
  }

  execFileSync(
    "openssl",
    [
      "smime",
      "-binary",
      "-sign",
      "-signer",
      certPath,
      "-inkey",
      keyPath,
      "-certfile",
      wwdrPemPath,
      "-in",
      manifestPath,
      "-out",
      signaturePath,
      "-outform",
      "DER",
    ],
    { stdio: "pipe" }
  );

  return fs.readFileSync(signaturePath);
}

function buildPassJSON({ config, fromCode, toCode, fromName, toName, rate, updated, denominations }) {
  const convertedFields = denominations.slice(0, 4).map((value, index) => {
    const source = formatAmount(value);
    const converted = rate ? formatAmount(value * rate) : "—";
    return {
      key: `note${index + 1}`,
      label: `${source} ${fromCode}`,
      value: rate ? `${converted} ${toCode}` : source,
    };
  });

  return {
    formatVersion: 1,
    passTypeIdentifier: config.passTypeId,
    serialNumber: `${fromCode}-${toCode}-${Date.now()}`,
    teamIdentifier: config.teamId,
    organizationName: "Tilo",
    description: `Cheat-sheet for ${fromName} to ${toName}`,
    foregroundColor: "rgb(255, 255, 255)",
    backgroundColor: "rgb(28, 12, 56)",
    labelColor: "rgb(214, 204, 236)",
    generic: {
      primaryFields: [
        {
          key: "pair",
          label: "Currency pair",
          value: `${fromCode} → ${toCode}`,
        },
      ],
      secondaryFields: [
        {
          key: "rate",
          label: "Live rate",
          value: rate ? `1 ${fromCode} = ${rate.toFixed(4)} ${toCode}` : "Rate unavailable",
        },
      ],
      auxiliaryFields: convertedFields.slice(0, 2),
      backFields: [
        {
          key: "notes",
          label: "Common denominations",
          value: denominations
            .map((value) => {
              const source = `${formatAmount(value)} ${fromCode}`;
              if (!rate) return source;
              return `${source} ≈ ${formatAmount(value * rate)} ${toCode}`;
            })
            .join("\n"),
        },
        {
          key: "updated",
          label: "Updated",
          value: updated,
        },
        {
          key: "about",
          label: "Tilo",
          value: "Pocket cheat-sheet generated by Tilo. Rates can move; check the app for the latest conversion.",
        },
      ],
    },
  };
}

function buildPkpass(query, config) {
  const fromCode = normaliseCode(query.from) || "USD";
  const toCode = normaliseCode(query.to) || "GBP";
  const fromName = typeof query.fromName === "string" && query.fromName.trim() ? query.fromName.trim() : fromCode;
  const toName = typeof query.toName === "string" && query.toName.trim() ? query.toName.trim() : toCode;
  const rate = parseRate(query.rate);
  const updated =
    typeof query.updated === "string" && query.updated.trim()
      ? query.updated.trim()
      : new Date().toISOString();
  const denominations = parseDenominations(query.denominations, fromCode);

  const files = [
    {
      name: "pass.json",
      data: Buffer.from(
        JSON.stringify(
          buildPassJSON({ config, fromCode, toCode, fromName, toName, rate, updated, denominations }),
          null,
          2
        ),
        "utf8"
      ),
    },
    { name: "icon.png", data: encodePNG(29, 29, paintIcon) },
    { name: passImageName("icon", 2), data: encodePNG(58, 58, paintIcon) },
    { name: passImageName("icon", 3), data: encodePNG(87, 87, paintIcon) },
    { name: "logo.png", data: encodePNG(160, 50, paintLogo) },
    { name: passImageName("logo", 2), data: encodePNG(320, 100, paintLogo) },
    { name: passImageName("logo", 3), data: encodePNG(480, 150, paintLogo) },
  ];

  // Serialise from pairs so every retina filename stays distinct in the manifest.
  const manifestPairs = files.map((file) => [file.name, sha1(file.data)]);
  const manifestBuffer = Buffer.from(
    `{${manifestPairs
      .map(([name, hash]) => `${JSON.stringify(name)}:${JSON.stringify(hash)}`)
      .join(",")}}`,
    "utf8"
  );

  const workDir = fs.mkdtempSync(path.join(os.tmpdir(), "tilo-pass-"));
  try {
    const signature = signManifest(manifestBuffer, config, workDir);
    return zipStore([
      ...files,
      { name: "manifest.json", data: manifestBuffer },
      { name: "signature", data: signature },
    ]);
  } finally {
    fs.rmSync(workDir, { recursive: true, force: true });
  }
}

module.exports = async function handler(req, res) {
  setCORS(res);

  if (req.method === "OPTIONS") {
    res.setHeader("Cache-Control", "no-store");
    res.status(204).end();
    return;
  }

  if (req.method !== "GET") {
    res.setHeader("Allow", "GET, OPTIONS");
    res.setHeader("Cache-Control", "no-store");
    res.status(405).json({ error: "Method not allowed" });
    return;
  }

  const config = signingConfig();
  if (!config) {
    res.setHeader("Cache-Control", "no-store");
    res.status(501).json({
      configured: false,
      reason: UNCONFIGURED_REASON,
    });
    return;
  }

  try {
    const pkpass = buildPkpass(req.query || {}, config);
    res.setHeader("Content-Type", "application/vnd.apple.pkpass");
    res.setHeader("Content-Disposition", 'attachment; filename="tilo-cheat-sheet.pkpass"');
    res.setHeader("Cache-Control", "no-store");
    res.status(200).send(pkpass);
  } catch (error) {
    console.error("Failed to sign Wallet pass", error);
    res.setHeader("Cache-Control", "no-store");
    res.status(500).json({ error: "Unable to create Wallet pass" });
  }
};
