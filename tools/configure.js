#!/usr/bin/env node
/*
  Minimal config patcher for Moltbot's ~/.clawdbot/moltbot.json.

  Why this exists:
  - We want non-technical users to avoid hand-editing JSON for common toggles.
  - We do *not* re-implement Moltbot's full schema here.

  Usage:
    node /opt/moltbot-safe-tools/configure.js set gateway.controlUi.allowInsecureAuth true

  Notes:
  - The file is expected to be JSON (not JSON5).
  - We overwrite atomically (write temp + rename) and keep a .bak.
*/

const fs = require('fs');
const path = require('path');

const STATE_DIR = process.env.MOLTBOT_STATE_DIR || '/home/node/.clawdbot';
const CONFIG_PATH = path.join(STATE_DIR, 'moltbot.json');

function die(msg) {
  console.error(msg);
  process.exit(1);
}

function parseValue(raw) {
  if (raw === 'true') return true;
  if (raw === 'false') return false;
  if (raw === 'null') return null;

  if (/^-?\d+(\.\d+)?$/.test(raw)) return Number(raw);

  const trimmed = raw.trim();
  if ((trimmed.startsWith('{') && trimmed.endsWith('}')) || (trimmed.startsWith('[') && trimmed.endsWith(']'))) {
    try {
      return JSON.parse(trimmed);
    } catch {
      // fallthrough
    }
  }

  return raw;
}

function setPath(obj, dottedPath, value) {
  const parts = dottedPath.split('.').filter(Boolean);
  if (parts.length === 0) die('Invalid path.');

  let cursor = obj;
  for (let i = 0; i < parts.length - 1; i++) {
    const k = parts[i];
    if (typeof cursor[k] !== 'object' || cursor[k] === null || Array.isArray(cursor[k])) {
      cursor[k] = {};
    }
    cursor = cursor[k];
  }
  cursor[parts[parts.length - 1]] = value;
}

function main() {
  const [cmd, dottedPath, rawValue] = process.argv.slice(2);
  if (cmd !== 'set') {
    die('Usage: configure.js set <dot.path> <value>');
  }
  if (!dottedPath) die('Missing <dot.path>.');
  if (rawValue === undefined) die('Missing <value>.');

  if (!fs.existsSync(CONFIG_PATH)) {
    die(`Config not found: ${CONFIG_PATH}. Run onboarding first.`);
  }

  const src = fs.readFileSync(CONFIG_PATH, 'utf8');
  let obj;
  try {
    obj = JSON.parse(src);
  } catch (e) {
    die(`Config is not valid JSON: ${CONFIG_PATH}. (${e.message})`);
  }

  const value = parseValue(rawValue);
  setPath(obj, dottedPath, value);

  const backup = CONFIG_PATH + '.bak';
  try {
    fs.copyFileSync(CONFIG_PATH, backup);
  } catch {
    // best-effort
  }

  const tmp = CONFIG_PATH + '.tmp';
  const out = JSON.stringify(obj, null, 2) + '\n';
  fs.writeFileSync(tmp, out, { mode: 0o600 });
  fs.renameSync(tmp, CONFIG_PATH);

  try { fs.chmodSync(CONFIG_PATH, 0o600); } catch {}
  try { fs.chmodSync(path.dirname(CONFIG_PATH), 0o700); } catch {}

  console.log(`Updated ${CONFIG_PATH}: set ${dottedPath} = ${JSON.stringify(value)}`);
  console.log(`Backup: ${backup}`);
}

main();
