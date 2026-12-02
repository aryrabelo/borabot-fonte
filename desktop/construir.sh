#!/usr/bin/env bash
# Constrói o app de Mac "Bora.Bot" (universal: arm64 + x86_64) na pasta que o desktop/aplicar.sh montou, assina,
# notariza e confere. Uso: desktop/README.md.
#
#   desktop/construir.sh [--sem-notarizar] [--so-conferir] PASTA
#
# Com a identidade Developer ID do time 8MVNTHV97B no keychain, assina com ela e notariza com a chave da API da
# Apple do 1Password (ops exec: id e issuer no env; o .p8 em ~/.private_keys/AuthKey_<id>.p8). Sem ela, assina
# ad hoc (o primeiro abrir pede "Abrir mesmo assim"). --sem-notarizar: assina sem notarizar (teste local).
# --so-conferir: não constrói; confere o .app que já está na PASTA e copia o .dmg.
# O .dmg vai para ~/Sites/temp-files/<ts>-app-mac-teste/ (BORABOT_DESKTOP_SAIDA), nunca para lugar público.
set -euo pipefail

IDENTIDADE="Developer ID Application: CODE REVIEW CONSULTORIA E SERVICOS LTDA (8MVNTHV97B)"
TIME_APPLE=8MVNTHV97B
NOME="Bora.Bot"
APP_ID="bot.bora.desktop"
ALVO=universal-apple-darwin
SIDECARS=(agentes-runner agent-browser agent-desktop agent-desktop-macos-helper)

falha() {
  echo "construir.sh: FAIL: $*" >&2
  exit 1
}

NOTARIZAR=1
SO_CONFERIR=0
PASTA=
while (($#)); do
  case $1 in
    --sem-notarizar) NOTARIZAR=0; shift ;;
    --so-conferir) SO_CONFERIR=1; shift ;;
    -h | --help) sed -n '2,11p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    -*) falha "argumento desconhecido $1" ;;
    *) PASTA=$1; shift ;;
  esac
done
[[ -n $PASTA ]] || falha "falta a PASTA do desktop/aplicar.sh"
D="$PASTA/apps/desktop"
BIN="$D/src-tauri/binaries"
# O target do cargo fica dentro da pasta do build (um CARGO_TARGET_DIR global, como o do m5, misturaria o .app e o
# .dmg de outro build com os deste).
export CARGO_TARGET_DIR="$D/src-tauri/target"
for bin in bun cargo jq lipo codesign xcrun spctl strings curl shasum; do
  command -v "$bin" >/dev/null || falha "falta $bin no PATH"
done
[[ $(jq -r '.productName' "$D/src-tauri/tauri.conf.json" 2>/dev/null) == "$NOME" ]] ||
  falha "$PASTA não tem a marca aplicada; rode desktop/aplicar.sh antes"
VERSAO=$(jq -r '.version' "$D/src-tauri/tauri.conf.json")
SERVIDOR=$(sed -nE 's/^pub const CLOUD: &str = "(.*)";$/\1/p' "$D/src-tauri/src/servers.rs")
[[ -n $SERVIDOR ]] || falha "não achei o CLOUD em servers.rs"

IDENTIDADES=$(security find-identity -v -p codesigning)
if grep -qF "\"$IDENTIDADE\"" <<<"$IDENTIDADES"; then
  ASSINATURA=developer-id
else
  ASSINATURA=adhoc
  NOTARIZAR=0
  echo "construir.sh: sem a identidade Developer ID no keychain: assinatura ad hoc, sem notarização" >&2
fi

# 1. Sidecars, como o .github/workflows/desktop.yml do upstream: o runner (bun compilado, por arquitetura), o
#    agent-browser e o agent-desktop fixados e conferidos pelo SHA-256 do machine-protocol.ts, e o lipo universal.
sidecars() {
  mkdir -p "$BIN"
  (
    cd "$PASTA"
    bun build --compile --target=bun-darwin-arm64 apps/server/runner/main.ts --outfile "$BIN/agentes-runner-aarch64-apple-darwin"
    bun build --compile --target=bun-darwin-x64 apps/server/runner/main.ts --outfile "$BIN/agentes-runner-x86_64-apple-darwin"
    bun -e '
      import { AGENT_BROWSER_SHA256, AGENT_BROWSER_VERSION, agentBrowserAsset } from "./packages/adapters/src/machine-protocol.ts";
      for (const target of ["darwin-arm64", "darwin-x64"]) {
        console.log([AGENT_BROWSER_VERSION, agentBrowserAsset(target), AGENT_BROWSER_SHA256[target]].join(" "));
      }
    ' | while read -r versao asset sha; do
      case $asset in
        *darwin-arm64) triplo=aarch64-apple-darwin ;;
        *darwin-x64) triplo=x86_64-apple-darwin ;;
        *) falha "agent-browser: asset inesperado $asset" ;;
      esac
      curl -fsSL --retry 3 -o "$BIN/agent-browser-$triplo" \
        "https://github.com/vercel-labs/agent-browser/releases/download/v$versao/$asset"
      echo "$sha  $BIN/agent-browser-$triplo" | shasum -a 256 -c -
    done
    bun apps/desktop/scripts/fetch-agent-desktop.ts "$BIN" aarch64-apple-darwin x86_64-apple-darwin
  )
  for nome in "${SIDECARS[@]}"; do
    lipo -create -output "$BIN/$nome-$ALVO" "$BIN/$nome-aarch64-apple-darwin" "$BIN/$nome-x86_64-apple-darwin"
  done
  chmod +x "$BIN"/*
  local resposta
  resposta=$(echo '{"text":"git push origin main","how":"ask","code":false}' | "$BIN/agentes-runner-$ALVO" script-check)
  grep -q '"pushes":\[' <<<"$resposta" || falha "o runner compilado não responde ao script-check"
}

# 2. Build. Sem o tauri.native.conf.json: o app não leva o servidor ("Rodar neste computador" não aparece).
#    Sem identidade, o tauri.adhoc.conf.json do upstream (sem hardened runtime, que com assinatura ad hoc impede o
#    processo de conteúdo do WebKit de subir) e nenhuma APPLE_* no ambiente.
empacotar() {
  if [[ $ASSINATURA == adhoc ]]; then
    (cd "$D" && env -u APPLE_SIGNING_IDENTITY bun run tauri build --target "$ALVO" --bundles app,dmg \
      --config src-tauri/tauri.adhoc.conf.json)
  elif ((NOTARIZAR)); then
    # O id e o issuer só existem no env do filho; o .p8 é o arquivo local da mesma chave.
    # shellcheck disable=SC2016 # expandido no bash filho, onde o id existe
    APPLE_SIGNING_IDENTITY=$IDENTIDADE ops exec borabot-desktop-apple-api-key --as APPLE_API_KEY \
      borabot-desktop-apple-api-issuer --as APPLE_API_ISSUER -- bash -c '
        export APPLE_API_KEY_PATH="$HOME/.private_keys/AuthKey_${APPLE_API_KEY}.p8"
        [[ -f $APPLE_API_KEY_PATH ]] || { echo "construir.sh: FAIL: falta o .p8 da chave em ~/.private_keys" >&2; exit 1; }
        cd "$1" && bun run tauri build --target "$2" --bundles app,dmg
      ' _ "$D" "$ALVO"
  else
    (cd "$D" && APPLE_SIGNING_IDENTITY=$IDENTIDADE bun run tauri build --target "$ALVO" --bundles app,dmg)
  fi
}

if ((SO_CONFERIR == 0)); then
  sidecars
  empacotar
fi

# 3. Conferências.
PACOTE="$CARGO_TARGET_DIR/$ALVO/release/bundle"
APP="$PACOTE/macos/$NOME.app"
[[ -d $APP ]] || falha "não achei $APP"
DMG=$(ls "$PACOTE"/dmg/*.dmg)
[[ $(defaults read "$APP/Contents/Info.plist" CFBundleIdentifier) == "$APP_ID" ]] || falha "CFBundleIdentifier não é $APP_ID"
EXEC="$APP/Contents/MacOS/$(defaults read "$APP/Contents/Info.plist" CFBundleExecutable)"
[[ $(lipo -archs "$EXEC") == "x86_64 arm64" ]] || falha "o executável não é universal: $(lipo -archs "$EXEC")"
ESQUEMAS=$(plutil -extract CFBundleURLTypes json -o - "$APP/Contents/Info.plist" | jq -c '[.[].CFBundleURLSchemes[]]')
[[ $ESQUEMAS == '["borabot"]' ]] || falha "o .app registra os esquemas $ESQUEMAS, esperado só [\"borabot\"]"
codesign --verify --deep --strict --verbose=2 "$APP" 2>&1 | tail -2
for nome in "${SIDECARS[@]}"; do
  codesign --verify --strict "$APP/Contents/MacOS/$nome" || falha "sidecar $nome sem assinatura válida"
done
for f in LICENSE NOTICE licenses/agent-browser/LICENSE licenses/agent-desktop/LICENSE licenses/bun/LICENSE.md; do
  [[ -s $APP/Contents/Resources/$f ]] || falha "o .app não traz $f"
done
[[ ! -e $APP/Contents/Resources/server ]] || falha "o .app traz o servidor local (tauri.native.conf.json)"
ASSINADO=$(codesign -dv "$APP" 2>&1)
if [[ $ASSINATURA == adhoc ]]; then
  grep -qx 'Signature=adhoc' <<<"$ASSINADO" || falha "esperava assinatura ad hoc"
else
  grep -qx "TeamIdentifier=$TIME_APPLE" <<<"$ASSINADO" || falha "assinado por outro time"
fi
if ((NOTARIZAR)); then
  xcrun stapler validate "$APP"
  GATEKEEPER=$(spctl -a -vv -t exec "$APP" 2>&1)
  grep -q 'source=Notarized Developer ID' <<<"$GATEKEEPER" || falha "o Gatekeeper não vê o app notarizado: $GATEKEEPER"
  # O tauri notariza só o .app; o .dmg, que é o que se baixa, vai à Apple também e leva o próprio ticket.
  if ! xcrun stapler validate "$DMG" >/dev/null 2>&1; then
    # shellcheck disable=SC2016 # expandido no bash filho, onde o id existe
    ops exec borabot-desktop-apple-api-key --as APPLE_API_KEY borabot-desktop-apple-api-issuer --as APPLE_API_ISSUER \
      -- bash -c 'xcrun notarytool submit "$1" --key "$HOME/.private_keys/AuthKey_${APPLE_API_KEY}.p8" \
        --key-id "$APPLE_API_KEY" --issuer "$APPLE_API_ISSUER" --wait' _ "$DMG"
    xcrun stapler staple "$DMG"
  fi
  INSTALAR=$(spctl -a -vv -t install "$DMG" 2>&1)
  grep -q 'source=Notarized Developer ID' <<<"$INSTALAR" || falha "o Gatekeeper não vê o .dmg notarizado: $INSTALAR"
fi
# Nada do endereço, do id ou da telemetria do agentes.chat no executável (o Rust e a interface embutida nele).
# (strings para um arquivo: `strings | grep -q` com pipefail falha quando o grep sai antes do strings acabar.)
TEXTOS_EXEC="$PACOTE/strings-do-executavel.txt"
strings -a "$EXEC" >"$TEXTOS_EXEC"
SOBRA=$(grep -E 'app\.agentes\.chat|chat\.agentes\.desktop|telemetry\.agentes\.chat' "$TEXTOS_EXEC" | sort -u || true)
[[ -z $SOBRA ]] || falha "o executável cita o agentes.chat:"$'\n'"$SOBRA"
grep -qF "$SERVIDOR" "$TEXTOS_EXEC" || falha "o executável não cita $SERVIDOR"

# 4. O .dmg para o scratch (descartável), com o que o assinou.
SAIDA=${BORABOT_DESKTOP_SAIDA:-$HOME/Sites/temp-files/$(date +%Y%m%d-%H%M%S)-app-mac-teste}
mkdir -p "$SAIDA"
touch "$SAIDA/.descartavel"
cp "$DMG" "$SAIDA/"
{
  echo "servidor: $SERVIDOR"
  echo "versão: $VERSAO ($APP_ID, $(lipo -archs "$EXEC"))"
  grep -E '^(Identifier|TeamIdentifier|Authority=Developer ID Application|Signature)' <<<"$ASSINADO"
  if ((NOTARIZAR)); then spctl -a -vv -t exec "$APP" 2>&1; spctl -a -vv -t install "$DMG" 2>&1; fi
} >"$SAIDA/assinatura.txt"
(cd "$SAIDA" && shasum -a 256 "$(basename "$DMG")" >"$(basename "$DMG").sha256")
echo "PASS $SAIDA/$(basename "$DMG") ($ASSINATURA, notarizado: $NOTARIZAR, servidor $SERVIDOR)"
