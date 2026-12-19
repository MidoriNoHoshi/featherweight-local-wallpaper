#!/usr/bin/env bash
set -euo pipefail

VAULT_PLUGINS_BASE="${OBSIDIAN_VAULT_PLUGINS:-$HOME/Aki Tatsuyama/.obsidian/plugins}"

if [ -f "manifest.json" ] && grep -q '"id"' manifest.json; then
  PLUGIN_ID=$(grep '"id"' manifest.json | head -1 | sed -E 's/.*"id"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
else
  PLUGIN_ID=$(basename "$(pwd)")
fi

if [ -f "manifest.json" ] && grep -q '"version"' manifest.json; then
  PLUGIN_VERSION=$(grep '"version"' manifest.json | head -1 | sed -E 's/.*"version"[[:space:]]*:[[:space:]]*"([^"]+)".*/\1/')
else
  PLUGIN_VERSION="1.0.0"
fi

REPO_URL=$(git remote get-url origin 2>/dev/null | sed -E 's#^.*github\.com[:/]#https://github.com/#; s#\.git$##' || true)

VAULT_PLUGIN_DIR="${VAULT_PLUGINS_BASE}/${PLUGIN_ID}"

ensure_deps() {
  if [ ! -d "node_modules" ]; then
    if [ -f "package.json" ]; then
      echo "==> node_modules missing. Installing dependencies..."
      npm install
    else
      echo "==> Error: No package.json found in current directory."
      exit 1
    fi
  fi
}

cmd_bump() {
  local target="${1:-patch}"

  node -e "
    const fs = require('fs');

    if (!fs.existsSync('manifest.json')) {
      console.error('==> Error: manifest.json not found.');
      process.exit(1);
    }

    const manifest = JSON.parse(fs.readFileSync('manifest.json', 'utf8'));
    const currentVersion = manifest.version || '1.0.0';
    const minAppVersion = manifest.minAppVersion || '1.0.0';

    let nextVersion = '$target';

    if (['patch', 'minor', 'major'].includes('$target')) {
      const parts = currentVersion.split('.').map(Number);
      if (parts.length !== 3 || parts.some(isNaN)) {
        console.error('==> Error: Invalid semver format in manifest.json:', currentVersion);
        process.exit(1);
      }
      if ('$target' === 'patch') parts[2] += 1;
      if ('$target' === 'minor') { parts[1] += 1; parts[2] = 0; }
      if ('$target' === 'major') { parts[0] += 1; parts[1] = 0; parts[2] = 0; }
      nextVersion = parts.join('.');
    } else {
      if (!/^\d+\.\d+\.\d+$/.test(nextVersion)) {
        console.error('==> Error: Target version must match x.y.z format, received:', nextVersion);
        process.exit(1);
      }
    }

    console.log(\`==> Bumping version: \${currentVersion} -> \${nextVersion}\`);

    // 1. manifest.json
    manifest.version = nextVersion;
    fs.writeFileSync('manifest.json', JSON.stringify(manifest, null, '\t') + '\n');
    console.log('    ✓ Updated manifest.json');

    // 2. package.json
    if (fs.existsSync('package.json')) {
      const pkg = JSON.parse(fs.readFileSync('package.json', 'utf8'));
      pkg.version = nextVersion;
      fs.writeFileSync('package.json', JSON.stringify(pkg, null, 2) + '\n');
      console.log('    ✓ Updated package.json');
    }

    if (fs.existsSync('package-lock.json')) {
      const lock = JSON.parse(fs.readFileSync('package-lock.json', 'utf8'));
      lock.version = nextVersion;
      if (lock.packages && lock.packages['']) lock.packages[''].version = nextVersion;
      fs.writeFileSync('package-lock.json', JSON.stringify(lock, null, 2) + '\n');
      console.log('    ✓ Updated package-lock.json');
    }

    // 3. versions.json
    let versions = {};
    if (fs.existsSync('versions.json')) {
      try {
        versions = JSON.parse(fs.readFileSync('versions.json', 'utf8'));
      } catch (e) {
        versions = {};
      }
    }
    versions[nextVersion] = minAppVersion;
    fs.writeFileSync('versions.json', JSON.stringify(versions, null, '\t') + '\n');
    console.log(\`    ✓ Updated versions.json (\${nextVersion}: \${minAppVersion})\`);

    console.log('==> Version bump complete.');
  "
}

cmd_link() {
  mkdir -p "${VAULT_PLUGINS_BASE}"

  if [ -L "${VAULT_PLUGIN_DIR}" ]; then
    local current_target
    current_target=$(readlink "${VAULT_PLUGIN_DIR}")
    if [ "${current_target}" = "$(pwd)" ]; then
      return 0
    fi
    rm "${VAULT_PLUGIN_DIR}"
  fi

  if [ -d "${VAULT_PLUGIN_DIR}" ]; then
    local backup="${VAULT_PLUGIN_DIR}.bak-$(date +%s)"
    echo "==> Existing directory found. Moving to ${backup}"
    mv "${VAULT_PLUGIN_DIR}" "${backup}"
  fi

  ln -s "$(pwd)" "${VAULT_PLUGIN_DIR}"
  echo "==> Symlink active: ${VAULT_PLUGIN_DIR} -> $(pwd)"
}

cmd_setup() {
  echo "==> Initializing environment for '${PLUGIN_ID}'..."
  ensure_deps
  cmd_link
  echo "==> Setup complete."
}

cmd_dev() {
  ensure_deps
  cmd_link
  echo "==> Starting build watcher for '${PLUGIN_ID}'..."
  touch .hotreload 2>/dev/null || true
  exec npm run dev
}

cmd_build() {
  ensure_deps
  cmd_link
  echo "==> Running production build for '${PLUGIN_ID}'..."
  npm run build
}

cmd_check() {
  ensure_deps
  if [ -f "tsconfig.json" ]; then
    echo "==> Running TypeScript compiler check..."
    npx tsc --noEmit
  fi

  if npm run | grep -qE '^[[:space:]]*lint$'; then
    echo "==> Running linter..."
    npm run lint
  elif [ -f "eslint.config.mjs" ] || [ -f "eslint.config.js" ] || [ -f ".eslintrc.json" ] || [ -f ".eslintrc.js" ]; then
    echo "==> Running ESLint..."
    npx eslint .
  fi

  cmd_build
  echo "==> All checks passed."
}

cmd_release() {
  cmd_check
  echo "==> Packaging into ./dist..."
  rm -rf dist
  mkdir -p dist

  if [ -f "styles.css" ]; then
    cp styles.css dist/styles.css
  elif [ -f "src/styles.css" ]; then
    cp src/styles.css dist/styles.css
  fi

  cp main.js manifest.json dist/
  echo "==> Distribution artifacts staged:"
  ls -lh dist/
}

manifest_version() {
  node -p "require('./manifest.json').version"
}

die() {
  echo "==> Error: $*" >&2
  exit 1
}

cmd_publish() {
  local target="${1:-}"
  local branch version remote_tags

  branch=$(git branch --show-current)
  [ "$branch" = "main" ] || die "Publish from main (you are on '${branch}')."

  echo "==> Checking GitHub..."
  git fetch --quiet origin main || die "Could not reach GitHub. Try again."
  git merge-base --is-ancestor origin/main HEAD ||
    die "GitHub has commits you don't. Run: git pull --rebase"
  remote_tags=$(git ls-remote --tags origin) || die "Could not reach GitHub. Try again."

  # Fail on type or lint errors before any version file changes
  cmd_check

  if [ -n "$target" ]; then
    cmd_bump "$target"
  fi
  version=$(manifest_version)

  if grep -qE "refs/tags/${version//./\\.}$" <<<"$remote_tags"; then
    die "${version} is already published. Run: ./dev.sh publish patch (or minor / major)"
  fi

  echo ""
  echo "==> About to publish ${version}. Uncommitted files that will be included:"
  git status --short
  local answer=""
  read -r -p "==> Commit, tag and push ${version}? [y/N] " answer || true
  if [[ ! "$answer" =~ ^[Yy]$ ]]; then
    echo "==> Stopped. Nothing was committed or pushed."
    [ -z "$target" ] || echo "    The version is now ${version}; run './dev.sh publish' (no argument) to publish it."
    return 1
  fi

  git add -A
  git diff --cached --quiet || git commit -m "Release ${version}"
  # -f moves a local-only tag left over from an earlier failed push
  git tag -f -a "$version" -m "Release ${version}"
  git push --atomic origin main "refs/tags/${version}" ||
    die "Push failed. Fix the problem, then run: ./dev.sh publish (no argument)"

  echo ""
  echo "==> Pushed. GitHub is now building the release (about a minute):"
  echo "    Progress: ${REPO_URL}/actions"
  echo "    Release:  ${REPO_URL}/releases/tag/${version}"
}

cmd_help() {
  cat <<EOF
Usage: ./dev.sh [command]

Detected Plugin : ${PLUGIN_ID} (v${PLUGIN_VERSION})
Vault Target    : ${VAULT_PLUGIN_DIR}

Commands:
  setup              Run npm install and establish vault symlink without starting build
  dev                Verify dependencies, establish symlink, and start npm run dev (watch)
  build              Verify dependencies, establish symlink, and run production build
  bump [target]      Bump version across manifest, package, and versions.json
                     target: patch (default) | minor | major | explicit (e.g. 1.0.2)
  link               Create/verify symlink from this repository to your vault
  check              Run tsc, ESLint (if configured), and production build
  release            Run full check suite and copy release assets into ./dist/
  publish [target]   Check, bump (if target given), commit, tag and push;
                     GitHub Actions then creates the release
                     target: patch | minor | major | x.y.z (omit to publish
                     the current version)
  help               Display this message
EOF
}

case "${1:-help}" in
setup) cmd_setup ;;
dev) cmd_dev ;;
build) cmd_build ;;
bump)
  shift
  cmd_bump "${1:-patch}"
  ;;
link) cmd_link ;;
check) cmd_check ;;
release) cmd_release ;;
publish)
  shift
  cmd_publish "${1:-}"
  ;;
help | -h | --help) cmd_help ;;
*)
  echo "Unknown command: $1"
  echo ""
  cmd_help
  exit 1
  ;;
esac
