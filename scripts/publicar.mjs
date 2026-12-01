import { execSync } from 'node:child_process';
import fs from 'node:fs';
import path from 'node:path';

const ROOT_DIR = process.cwd();

function loadEnvLocal() {
  const envPath = path.join(ROOT_DIR, '.env.local');
  if (!fs.existsSync(envPath)) return;
  const content = fs.readFileSync(envPath, 'utf8');
  for (const rawLine of content.split(/\r?\n/)) {
    const line = rawLine.trim();
    if (!line || line.startsWith('#')) continue;
    const eqIndex = line.indexOf('=');
    if (eqIndex === -1) continue;
    const key = line.slice(0, eqIndex).trim();
    let value = line.slice(eqIndex + 1).trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1);
    }
    if (key && !(key in process.env)) {
      process.env[key] = value;
    }
  }
}

function run(command, options = {}) {
  return execSync(command, {
    cwd: ROOT_DIR,
    stdio: options.capture ? ['ignore', 'pipe', 'pipe'] : 'inherit',
    encoding: 'utf8',
  });
}

async function main() {
  loadEnvLocal();

  const webhookUrl = (process.env.HOSTINGER_WEBHOOK_URL || '').trim();
  const customMessage = process.argv.slice(2).join(' ').trim();

  console.log('\n[1/4] Verificando compilación de producción (npm run build)...');
  run('npm run build');

  console.log('\n[2/4] Comprobando cambios en Git...');
  const statusOutput = run('git status --porcelain', { capture: true }).trim();

  if (statusOutput) {
    const now = new Date();
    const pad = (n) => String(n).padStart(2, '0');
    const stamp = `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())} ${pad(now.getHours())}:${pad(now.getMinutes())}`;
    const commitMsg = customMessage || `chore: actualizar y publicar (${stamp})`;

    console.log('Cambios detectados. Creando commit...');
    run('git add -A');
    run(`git commit -m ${JSON.stringify(commitMsg)}`);
  } else {
    console.log('No hay cambios locales pendientes de commit.');
  }

  console.log('\n[3/4] Subiendo a GitHub (origin main)...');
  run('git push origin main');

  console.log('\n[4/4] Actualizando Hostinger mediante Webhook...');
  if (!webhookUrl) {
    console.error('\nAVISO: No se encontró HOSTINGER_WEBHOOK_URL en .env.local ni en las variables de entorno.');
    console.error('GitHub se actualizó correctamente, pero no se pudo disparar el despliegue en Hostinger.');
    console.error('Añade HOSTINGER_WEBHOOK_URL="https://webhooks.hostinger.com/deploy/..." en tu archivo .env.local y vuelve a intentarlo.');
    process.exit(1);
  }

  const response = await fetch(webhookUrl, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      'User-Agent': 'SmartLexEc-Deploy/1.0',
    },
    body: JSON.stringify({
      ref: 'refs/heads/main',
      source: 'smartlex-ec-cli',
    }),
  });

  if (!response.ok) {
    const bodyText = await response.text().catch(() => '');
    console.error(`\nERROR: Hostinger respondió con código ${response.status}. ${bodyText.slice(0, 200)}`);
    process.exit(1);
  }

  console.log(`\n¡Listo! GitHub actualizado y despliegue disparado en Hostinger (HTTP ${response.status}).`);
}

main().catch((err) => {
  console.error('\nError durante la publicación:', err?.message || err);
  process.exit(1);
});
