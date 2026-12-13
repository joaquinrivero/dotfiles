import { spawnSync } from 'node:child_process';
import { existsSync, lstatSync, mkdirSync, mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs';
import { homedir } from 'node:os';
import { join, resolve } from 'node:path';

const sourceOf = entry => (typeof entry === 'string' ? entry : entry.source);
const isLocal = source => /^[~./]/.test(source);

// A local checkout and its git URL name the same package.
function sourceId(entry, remotes) {
  const source = sourceOf(entry);
  return (remotes[source] ?? source).replace(/^(git:|https:\/\/|git@)/, '').replace(/^([^/:]+):/, '$1/')
    .replace(/@[^/]*$/, '').replace(/\.git$/, '');
}

// shortcut: entries dropped from the repo stay on machines that had them, remove them by hand.
function profilePackages(current, base, adobe, useAdobe, remotes) {
  const id = entry => sourceId(entry, remotes);
  const live = current.filter(entry => remotes[sourceOf(entry)] !== null);
  const have = new Set(live.map(id));
  const adobeIds = new Set(adobe.map(id));
  const merged = [...live, ...[...base, ...(useAdobe ? adobe : [])].filter(entry => !have.has(id(entry)))];
  return useAdobe ? merged : merged.filter(entry => !adobeIds.has(id(entry)));
}

function modelPreferences({ defaultProvider, defaultModel, enabledModels }, useAdobe, legacy) {
  // Drop inherited account-specific selections, not local Copilot preferences.
  const skipProvider = provider => (legacy && provider === 'github-copilot')
    || ((!useAdobe || legacy) && provider === 'adobe');
  const models = enabledModels?.filter(model => !skipProvider(model.split('/')[0]));
  return {
    ...(!skipProvider(defaultProvider) && { defaultProvider, defaultModel }),
    ...(models?.length && { enabledModels: models }),
  };
}

// The repo wins for every key it sets. Packages merge so local installs and checkouts survive.
function composeSettings(base, adobe, current, useAdobe, legacy, remotes) {
  const { defaultProvider, defaultModel, enabledModels, ...settings } = { ...current, ...base };
  return {
    ...settings,
    packages: profilePackages(current.packages ?? [], base.packages, adobe.packages, useAdobe, remotes),
    ...modelPreferences({ defaultProvider, defaultModel, enabledModels }, useAdobe, legacy),
  };
}

function usesAdobe(home) {
  const identities = [
    ['--global', '--includes'],
    ['--file', join(home, '.gitconfig.d/adobe.inc')],
    ['--file', join(home, '.gitconfig.d/corp.inc')],
  ];
  return identities.some(args => {
    const result = spawnSync('git', ['config', ...args, '--get', 'user.email'], { encoding: 'utf8' });
    return result.status === 0 && result.stdout.trim() === 'jrivero@adobe.com';
  });
}

// Origin URL of each local package, null when the path is gone.
function localRemotes(packages, home, dir) {
  const sources = packages.map(sourceOf).filter(isLocal);
  return Object.fromEntries(sources.map(source => {
    const path = source.startsWith('~/') ? join(home, source.slice(2)) : resolve(dir, source);
    if (!existsSync(path)) return [source, null];
    const result = spawnSync('git', ['-C', path, 'remote', 'get-url', 'origin'], { encoding: 'utf8' });
    return [source, result.status === 0 ? result.stdout.trim() : source];
  }));
}

function readSettings(path) {
  try {
    return JSON.parse(readFileSync(path, 'utf8'));
  } catch (error) {
    if (error.code === 'ENOENT') return {};
    throw error;
  }
}

function writeSettings(dir, path, settings) {
  mkdirSync(dir, { recursive: true });
  const tmp = mkdtempSync(join(dir, '.settings-'));
  try {
    const file = join(tmp, 'settings.json');
    writeFileSync(file, `${JSON.stringify(settings, null, 2)}\n`, { mode: 0o600 });
    renameSync(file, path);
  } finally {
    rmSync(tmp, { recursive: true });
  }
}

const home = homedir();
const dir = process.env.PI_CODING_AGENT_DIR || join(home, '.pi/agent');
const path = join(dir, 'settings.json');
const useAdobe = usesAdobe(home);
const current = readSettings(path);
const base = readSettings(new URL('./base.json', import.meta.url));
const adobe = readSettings(new URL('./adobe.json', import.meta.url));
const legacy = lstatSync(path, { throwIfNoEntry: false })?.isSymbolicLink();
const remotes = localRemotes(current.packages ?? [], home, dir);
const next = composeSettings(base, adobe, current, useAdobe, legacy, remotes);
if (legacy || JSON.stringify(current) !== JSON.stringify(next)) {
  writeSettings(dir, path, next);
}
console.log(useAdobe ? 'adobe' : 'personal');
