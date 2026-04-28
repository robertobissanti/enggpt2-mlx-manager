#!/bin/zsh

set -e

# ============================================================
# EngGPT2-16B-A3B MLX + Open WebUI manager for macOS
# ============================================================
#
# Author: Roberto Bissanti <roberto.bissanti@gmail.com>
# Created: 2026-04-27
# Copyright (C) 2026 Roberto Bissanti
# License: GNU General Public License v2.0 only (GPL-2.0-only)
# SPDX-License-Identifier: GPL-2.0-only
#
# Usage:
#   ./enggpt2-manager.command --install
#   ./enggpt2-manager.command --install --model 4bit
#   ./enggpt2-manager.command --install --model 8bit
#   ./enggpt2-manager.command --install --model 16bit
#   ./enggpt2-manager.command --start
#   ./enggpt2-manager.command --start --model 4bit
#   ./enggpt2-manager.command --start --model 8bit
#   ./enggpt2-manager.command --start --model 16bit
#   ./enggpt2-manager.command --start --model 4bit --think
#   ./enggpt2-manager.command --start --model 4bit --temp 0.1
#   ./enggpt2-manager.command --stop
#   ./enggpt2-manager.command --status
#
# Designed for Apple Silicon macOS.
# ============================================================

# ------------------------------------------------------------
# Model selection
# ------------------------------------------------------------
#
# MODEL_VARIANT can be:
#   4bit   -> recommended, best speed/RAM tradeoff
#   8bit   -> heavier, more precision
#   16bit  -> unquantized MLX conversion
#
# You can select it in three ways:
#   1. command line: ./enggpt2-manager.command --start --model 8bit
#   2. environment:  MODEL_VARIANT=8bit ./enggpt2-manager.command --start
#   3. edit default below
#
# Runtime options:
#   --think       -> enable model thinking in the chat template
#   --temp VALUE  -> set the MLX server default temperature
#
# ------------------------------------------------------------

MODEL_VARIANT="${MODEL_VARIANT:-4bit}"
THINKING_ENABLED="${THINKING_ENABLED:-false}"
SERVER_TEMP="${SERVER_TEMP:-}"

SCRIPT_PATH="${0:A}"
SCRIPT_CMD="\"$SCRIPT_PATH\""

PROJECT_DIR="$HOME/dev/EngGPT2"
VENV_DIR="$PROJECT_DIR/.venv-enggpt-mlx"
MANAGER_SCRIPT="$PROJECT_DIR/enggpt2-manager.command"

# Pinned clean commit for reproducible installs on a fresh machine.
# It contains EngGPT MoE support plus ignores for local dev artifacts.
PATCHED_MLX_REF="${PATCHED_MLX_REF:-cc7fba24e6d1599968f98b5b40fb58cc8906f222}"
PATCHED_MLX_REPO="${PATCHED_MLX_REPO:-git+https://github.com/robertobissanti/mlx-lm-enggpt.git@$PATCHED_MLX_REF}"

MLX_HOST="127.0.0.1"
MLX_PORT="8080"

OPEN_WEBUI_CONTAINER="open-webui"
OPEN_WEBUI_PORT="3000"

LOG_DIR="$HOME/Library/Logs/EngGPT2"
MLX_LOG="$LOG_DIR/mlx-server.log"

START_MLX_SCRIPT="$PROJECT_DIR/start-mlx-server.command"
START_WEBUI_SCRIPT="$PROJECT_DIR/start-openwebui.command"
STOP_SCRIPT="$PROJECT_DIR/stop-enggpt.command"
README_FILE="$PROJECT_DIR/README.md"

mkdir -p "$LOG_DIR"

set_model_vars() {
  case "$MODEL_VARIANT" in
    4bit|4-bit|q4|Q4)
      MODEL_VARIANT="4bit"
      MODEL_REPO="robertobissanti/EngGPT2-16B-A3B-MLX-4bit"
      MODEL_DIR="$PROJECT_DIR/EngGPT2-16B-A3B-MLX-4bit"
      MODEL_ALIAS_NAME="enggpt2-mlx-4bit"
      MODEL_DESCRIPTION="MLX 4-bit, recommended"
      DEFAULT_TEMP="0.2"
      DEFAULT_TOP_P="0.9"
      DEFAULT_MAX_TOKENS="2048"
      ;;
    8bit|8-bit|q8|Q8)
      MODEL_VARIANT="8bit"
      MODEL_REPO="robertobissanti/EngGPT2-16B-A3B-MLX-8bit"
      MODEL_DIR="$PROJECT_DIR/EngGPT2-16B-A3B-MLX-8bit"
      MODEL_ALIAS_NAME="enggpt2-mlx-8bit"
      MODEL_DESCRIPTION="MLX 8-bit"
      DEFAULT_TEMP="0.2"
      DEFAULT_TOP_P="0.9"
      DEFAULT_MAX_TOKENS="2048"
      ;;
    16bit|16-bit|bf16|fp16|unquantized|full)
      MODEL_VARIANT="16bit"
      MODEL_REPO="robertobissanti/EngGPT2-16B-A3B-MLX"
      MODEL_DIR="$PROJECT_DIR/EngGPT2-16B-A3B-MLX"
      MODEL_ALIAS_NAME="enggpt2-mlx-16bit"
      MODEL_DESCRIPTION="MLX unquantized"
      DEFAULT_TEMP="0.2"
      DEFAULT_TOP_P="0.9"
      DEFAULT_MAX_TOKENS="2048"
      ;;
    *)
      echo "ERRORE: variante modello non valida: $MODEL_VARIANT"
      echo "Valori ammessi: 4bit, 8bit, 16bit"
      exit 1
      ;;
  esac

  if [ -n "$SERVER_TEMP" ]; then
    DEFAULT_TEMP="$SERVER_TEMP"
  fi

  CHAT_TEMPLATE_ARGS="{\"enable_thinking\": $THINKING_ENABLED}"

  MODEL_ALIAS_DIR="$HOME/models"
  MODEL_ALIAS="$MODEL_ALIAS_DIR/$MODEL_ALIAS_NAME"
}

print_header() {
  echo ""
  echo "============================================================"
  echo " EngGPT2 MLX + Open WebUI manager"
  echo "============================================================"
  echo ""
}

usage() {
  print_header
  echo "Usage:"
  echo "  $SCRIPT_CMD --install [--model 4bit|8bit|16bit]"
  echo "  $SCRIPT_CMD --start   [--model 4bit|8bit|16bit] [--think] [--temp VALUE]"
  echo "  $SCRIPT_CMD --stop"
  echo "  $SCRIPT_CMD --status"
  echo "  $SCRIPT_CMD --help"
  echo ""
  echo "Default model variant: $MODEL_VARIANT"
  echo ""
  echo "Runtime options:"
  echo "  --think              abilita enable_thinking nel chat template"
  echo "  --think true|false   imposta esplicitamente enable_thinking"
  echo "  --no-think           disabilita enable_thinking"
  echo "  --temp VALUE         imposta la temperatura di default del server MLX"
  echo ""
  echo "Examples:"
  echo "  $SCRIPT_CMD --install --model 4bit"
  echo "  $SCRIPT_CMD --start --model 4bit"
  echo "  $SCRIPT_CMD --start --model 4bit --think --temp 0.1"
  echo "  $SCRIPT_CMD --install --model 8bit"
  echo "  $SCRIPT_CMD --start --model 8bit"
  echo "  $SCRIPT_CMD --install --model 16bit"
  echo "  $SCRIPT_CMD --start --model 16bit"
  echo ""
  echo "Alternative via environment variable:"
  echo "  MODEL_VARIANT=8bit $SCRIPT_CMD --start"
  echo "  THINKING_ENABLED=true SERVER_TEMP=0.1 $SCRIPT_CMD --start --model 4bit"
  echo ""
}

normalize_runtime_options() {
  case "$THINKING_ENABLED" in
    true|TRUE|1|yes|YES|y|Y|on|ON)
      THINKING_ENABLED="true"
      ;;
    false|FALSE|0|no|NO|n|N|off|OFF)
      THINKING_ENABLED="false"
      ;;
    *)
      echo "ERRORE: --think accetta true/false, 1/0, yes/no oppure on/off"
      exit 1
      ;;
  esac

  if [ -n "$SERVER_TEMP" ] && ! [[ "$SERVER_TEMP" =~ '^([0-9]+([.][0-9]+)?|[.][0-9]+)$' ]]; then
    echo "ERRORE: --temp richiede un numero, ad esempio 0.1, 0.2 o 1.0"
    exit 1
  fi
}

parse_args() {
  ACTION=""

  while [ $# -gt 0 ]; do
    case "$1" in
      --install|--start|--stop|--status|--help|-h)
        ACTION="$1"
        shift
        ;;
      --model)
        if [ -z "$2" ]; then
          echo "ERRORE: --model richiede un valore: 4bit, 8bit o 16bit"
          exit 1
        fi
        MODEL_VARIANT="$2"
        shift 2
        ;;
      --model=*)
        MODEL_VARIANT="${1#*=}"
        shift
        ;;
      --think)
        if [ $# -ge 2 ] && [[ "$2" != --* ]]; then
          THINKING_ENABLED="$2"
          shift 2
        else
          THINKING_ENABLED="true"
          shift
        fi
        ;;
      --think=*)
        THINKING_ENABLED="${1#*=}"
        shift
        ;;
      --no-think)
        THINKING_ENABLED="false"
        shift
        ;;
      --temp)
        if [ -z "$2" ]; then
          echo "ERRORE: --temp richiede un valore numerico"
          exit 1
        fi
        SERVER_TEMP="$2"
        shift 2
        ;;
      --temp=*)
        SERVER_TEMP="${1#*=}"
        shift
        ;;
      *)
        echo "Opzione non riconosciuta: $1"
        usage
        exit 1
        ;;
    esac
  done

  if [ -z "$ACTION" ]; then
    ACTION="--help"
  fi

  normalize_runtime_options
  set_model_vars
}

require_apple_silicon_warning() {
  ARCH="$(uname -m)"
  if [ "$ARCH" != "arm64" ]; then
    echo "ATTENZIONE: questo script è pensato per Mac Apple Silicon."
    echo "Architettura rilevata: $ARCH"
    echo "MLX funziona correttamente solo su Apple Silicon."
    echo ""
    read "CONTINUE?Vuoi continuare comunque? [y/N] "
    if [[ "$CONTINUE" != "y" && "$CONTINUE" != "Y" ]]; then
      echo "Interrotto."
      exit 1
    fi
  fi
}

install_xcode_clt_if_needed() {
  echo "Controllo Xcode Command Line Tools..."

  if xcode-select -p >/dev/null 2>&1; then
    echo "Command Line Tools già installati: $(xcode-select -p)"
  else
    echo "Command Line Tools non trovati."
    echo "Apro installer Apple. Completa l'installazione e poi rilancia:"
    echo "  $SCRIPT_CMD --install --model $MODEL_VARIANT"
    xcode-select --install || true
    exit 0
  fi
}

install_homebrew_if_needed() {
  echo ""
  echo "Controllo Homebrew..."

  if command -v brew >/dev/null 2>&1; then
    echo "Homebrew già installato: $(brew --version | head -1)"
  else
    echo "Homebrew non trovato. Lo installo..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

    if [ -x "/opt/homebrew/bin/brew" ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x "/usr/local/bin/brew" ]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
  fi

  if ! command -v brew >/dev/null 2>&1; then
    if [ -x "/opt/homebrew/bin/brew" ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x "/usr/local/bin/brew" ]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
  fi

  if ! command -v brew >/dev/null 2>&1; then
    echo "ERRORE: Homebrew non è disponibile nel PATH."
    echo "Chiudi e riapri il terminale, oppure aggiungi Homebrew al PATH."
    exit 1
  fi

  echo "Homebrew OK: $(brew --version | head -1)"
}

install_python_git_if_needed() {
  echo ""
  echo "Controllo Python 3.12..."

  if command -v python3.12 >/dev/null 2>&1; then
    echo "Python 3.12 già disponibile: $(python3.12 --version)"
  else
    echo "Python 3.12 non trovato. Lo installo..."
    brew install python@3.12
  fi

  if ! command -v python3.12 >/dev/null 2>&1; then
    echo "ERRORE: python3.12 non disponibile."
    exit 1
  fi

  echo ""
  echo "Controllo Git..."

  if command -v git >/dev/null 2>&1; then
    echo "Git già disponibile: $(git --version)"
  else
    echo "Git non trovato. Lo installo..."
    brew install git
  fi
}

install_docker_if_needed() {
  echo ""
  echo "Controllo Docker Desktop..."

  if [ -d "/Applications/Docker.app" ]; then
    echo "Docker Desktop già installato."
  else
    echo "Docker Desktop non trovato. Lo installo con Homebrew Cask..."
    brew install --cask docker
  fi
}

start_docker_if_needed() {
  echo ""
  echo "Controllo Docker..."

  if docker info >/dev/null 2>&1; then
    echo "Docker è già attivo."
    return
  fi

  echo "Docker non risponde. Apro Docker Desktop..."
  open -a Docker

  echo "Attendo che Docker sia pronto..."
  for i in {1..90}; do
    if docker info >/dev/null 2>&1; then
      echo "Docker è pronto."
      return
    fi

    sleep 2
  done

  echo "ERRORE: Docker non è partito entro il tempo previsto."
  echo "Apri Docker Desktop manualmente, completa eventuali richieste iniziali, poi rilancia."
  exit 1
}

create_project_and_venv() {
  echo ""
  echo "Creo/controllo cartella progetto..."

  mkdir -p "$PROJECT_DIR"
  cd "$PROJECT_DIR"

  echo "Cartella progetto: $PROJECT_DIR"

  echo ""
  echo "Controllo virtual environment..."

  if [ -d "$VENV_DIR" ] && [ -x "$VENV_DIR/bin/python" ]; then
    echo "Virtual environment già presente: $VENV_DIR"
  else
    echo "Creo virtual environment..."
    python3.12 -m venv "$VENV_DIR"
  fi

  source "$VENV_DIR/bin/activate"

  echo "Python attivo:"
  which python
  python --version
}

repair_pip_if_needed() {
  if python -m pip --version >/dev/null 2>&1; then
    return
  fi

  echo "pip non funziona in questa venv. Provo a ripristinarlo con ensurepip..."
  python -m ensurepip --upgrade --default-pip || true

  if python -m pip --version >/dev/null 2>&1; then
    echo "pip ripristinato."
    return
  fi

  echo "ensurepip non ha sovrascritto il pip danneggiato."
  echo "Rimuovo solo i file pip dalla venv e li rigenero..."

  python - <<'PY'
import shutil
import sysconfig
from pathlib import Path

site_packages = Path(sysconfig.get_paths()["purelib"])
for pattern in ("pip", "pip-*dist-info", "pip-*egg-info"):
    for path in site_packages.glob(pattern):
        if path.is_dir():
            shutil.rmtree(path)
        else:
            path.unlink()
PY

  python -m ensurepip --upgrade --default-pip

  if ! python -m pip --version >/dev/null 2>&1; then
    echo "ERRORE: impossibile ripristinare pip nella venv:"
    echo "  $VENV_DIR"
    exit 1
  fi

  echo "pip ripristinato."
}

install_python_packages() {
  echo ""
  repair_pip_if_needed

  echo ""
  echo "Aggiorno pip..."
  python -m pip install -U pip

  echo ""
  echo "Controllo patched mlx-lm..."

  if python - <<'PY' >/dev/null 2>&1
import mlx_lm
import mlx_lm.models.enggpt_moe
PY
  then
    echo "Patched mlx-lm già installato e modulo enggpt_moe disponibile."
  else
    echo "Installo patched mlx-lm dal fork GitHub..."
    echo "Ref: $PATCHED_MLX_REF"
    python -m pip install --force-reinstall --no-cache-dir "$PATCHED_MLX_REPO"
  fi

  echo ""
  echo "Verifico mlx-lm e enggpt_moe..."
  python - <<'PY'
import mlx_lm
import mlx_lm.models.enggpt_moe

print("mlx_lm:", mlx_lm.__file__)
print("enggpt_moe:", mlx_lm.models.enggpt_moe.__file__)
PY

  echo ""
  echo "Installo/aggiorno Hugging Face CLI..."
  python -m pip install -U "huggingface_hub[cli]"

  echo "hf usato:"
  which hf || true
}

download_model_if_needed() {
  echo ""
  echo "Controllo modello locale per variante: $MODEL_VARIANT"
  echo "Repository: $MODEL_REPO"

  if [ -f "$MODEL_DIR/config.json" ] && [ -f "$MODEL_DIR/tokenizer.json" ]; then
    echo "Modello già presente: $MODEL_DIR"
  else
    echo "Scarico modello da Hugging Face:"
    echo "$MODEL_REPO"

    hf download "$MODEL_REPO" \
      --local-dir "$MODEL_DIR"
  fi

  if [ ! -f "$MODEL_DIR/config.json" ]; then
    echo "ERRORE: modello non scaricato correttamente. Manca config.json."
    exit 1
  fi
}

create_model_alias() {
  echo ""
  echo "Creo alias modello corto..."

  mkdir -p "$MODEL_ALIAS_DIR"
  ln -sfn "$MODEL_DIR" "$MODEL_ALIAS"

  echo "Alias modello:"
  echo "$MODEL_ALIAS"
}

create_helper_scripts() {
  echo ""
  echo "Copio manager principale nella cartella progetto..."
  if [ "$SCRIPT_PATH" != "$MANAGER_SCRIPT" ]; then
    cp "$SCRIPT_PATH" "$MANAGER_SCRIPT"
  fi
  chmod +x "$MANAGER_SCRIPT"

  echo ""
  echo "Creo script di avvio server MLX per variante $MODEL_VARIANT..."

  cat > "$START_MLX_SCRIPT" <<EOF
#!/bin/zsh

MODEL_VARIANT="\${MODEL_VARIANT:-$MODEL_VARIANT}"
THINKING_ENABLED="\${THINKING_ENABLED:-$THINKING_ENABLED}"
SERVER_TEMP="\${SERVER_TEMP:-$DEFAULT_TEMP}"
SCRIPT_DIR="\$(cd "\$(dirname "\$0")" && pwd)"

"\$SCRIPT_DIR/enggpt2-manager.command" --start --model "\$MODEL_VARIANT" --think "\$THINKING_ENABLED" --temp "\$SERVER_TEMP"
EOF

  chmod +x "$START_MLX_SCRIPT"

  echo "Creo script di avvio Open WebUI..."

  cat > "$START_WEBUI_SCRIPT" <<'EOF'
#!/bin/zsh

OPEN_WEBUI_CONTAINER="open-webui"
OPEN_WEBUI_PORT="3000"
MLX_PORT="8080"

echo "Controllo Docker..."

if ! docker info >/dev/null 2>&1; then
  echo "Docker non risponde. Apro Docker Desktop..."
  open -a Docker

  until docker info >/dev/null 2>&1; do
    echo "Attendo Docker Desktop..."
    sleep 3
  done
fi

echo "Docker OK."

if docker ps --format '{{.Names}}' | grep -q "^${OPEN_WEBUI_CONTAINER}$"; then
  echo "Open WebUI già in esecuzione."
elif docker ps -a --format '{{.Names}}' | grep -q "^${OPEN_WEBUI_CONTAINER}$"; then
  echo "Open WebUI esiste ma è fermo. Lo avvio..."
  docker start "$OPEN_WEBUI_CONTAINER" >/dev/null
else
  echo "Creo e avvio Open WebUI..."
  docker run -d \
    --name "$OPEN_WEBUI_CONTAINER" \
    -p "$OPEN_WEBUI_PORT:8080" \
    -e WEBUI_AUTH=false \
    -e OPENAI_API_BASE_URL=http://host.docker.internal:$MLX_PORT/v1 \
    -e OPENAI_API_KEY=dummy \
    -v open-webui:/app/backend/data \
    --restart unless-stopped \
    ghcr.io/open-webui/open-webui:main >/dev/null
fi

echo "Attendo Open WebUI..."

for i in {1..60}; do
  if curl -s "http://localhost:$OPEN_WEBUI_PORT" >/dev/null 2>&1; then
    echo "Open WebUI pronto."
    break
  fi

  sleep 2
done

open "http://localhost:$OPEN_WEBUI_PORT/"
EOF

  chmod +x "$START_WEBUI_SCRIPT"

  echo "Creo script di stop..."

  cat > "$STOP_SCRIPT" <<'EOF'
#!/bin/zsh

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
"$SCRIPT_DIR/enggpt2-manager.command" --stop
EOF

  chmod +x "$STOP_SCRIPT"
}

create_readme() {
  echo ""
  echo "Creo README.md..."

  cat > "$README_FILE" <<EOF
# EngGPT2 MLX + Open WebUI Manager

## Autore e licenza

Autore: Roberto Bissanti

Email: roberto.bissanti@gmail.com

Data di creazione: 2026-04-27

Licenza: GNU General Public License v2.0 only (GPL-2.0-only)

Copyright (C) 2026 Roberto Bissanti

Questo pacchetto contiene uno script macOS per installare e avviare **EngGPT2-16B-A3B** in formato MLX con:

- fork patched di \`mlx-lm\` con supporto \`enggpt_moe\`
- modello MLX da Hugging Face
- server locale OpenAI-compatible
- Open WebUI via Docker

## File principale

\`\`\`text
enggpt2-manager.command
\`\`\`

## Requisiti

- Mac Apple Silicon
- macOS recente
- connessione internet
- spazio disco libero:
  - 4bit: circa 15 GB solo modello
  - 8bit: circa 20 GB solo modello
  - 16bit/non quantizzato: circa 29 GB solo modello

Lo script installa automaticamente, se mancanti:

- Xcode Command Line Tools
- Homebrew
- Python 3.12
- Git
- Docker Desktop
- pacchetti Python necessari
- modello selezionato da Hugging Face
- Open WebUI Docker container

## Varianti modello

Sono supportate tre varianti:

| Variante | Repo Hugging Face | Alias locale | Note |
|---|---|---|---|
| 4bit | robertobissanti/EngGPT2-16B-A3B-MLX-4bit | ~/models/enggpt2-mlx-4bit | consigliata |
| 8bit | robertobissanti/EngGPT2-16B-A3B-MLX-8bit | ~/models/enggpt2-mlx-8bit | più pesante |
| 16bit | robertobissanti/EngGPT2-16B-A3B-MLX | ~/models/enggpt2-mlx-16bit | non quantizzata |

## Installazione

Rendi eseguibile lo script:

\`\`\`bash
chmod +x enggpt2-manager.command
\`\`\`

Installa la versione consigliata 4bit:

\`\`\`bash
./enggpt2-manager.command --install --model 4bit
\`\`\`

Oppure installa la 8bit:

\`\`\`bash
./enggpt2-manager.command --install --model 8bit
\`\`\`

Oppure installa la 16bit/non quantizzata:

\`\`\`bash
./enggpt2-manager.command --install --model 16bit
\`\`\`

Se macOS chiede l’installazione dei Command Line Tools, completa l’installazione e poi rilancia il comando.

## Avvio

Avvia la 4bit:

\`\`\`bash
./enggpt2-manager.command --start --model 4bit
\`\`\`

Avvia la 8bit:

\`\`\`bash
./enggpt2-manager.command --start --model 8bit
\`\`\`

Avvia la 16bit:

\`\`\`bash
./enggpt2-manager.command --start --model 16bit
\`\`\`

Lo script avvia:

- Docker Desktop, se necessario
- server MLX su \`http://127.0.0.1:8080/v1\`
- Open WebUI su \`http://localhost:3000/\`

La pagina web viene aperta automaticamente.

## Opzioni runtime

Puoi abilitare il thinking del modello nel chat template:

\`\`\`bash
./enggpt2-manager.command --start --model 4bit --think
\`\`\`

Puoi anche impostarlo esplicitamente:

\`\`\`bash
./enggpt2-manager.command --start --model 4bit --think false
./enggpt2-manager.command --start --model 4bit --no-think
\`\`\`

Puoi modificare la temperatura di default del server MLX:

\`\`\`bash
./enggpt2-manager.command --start --model 4bit --temp 0.1
\`\`\`

Le due opzioni possono essere combinate:

\`\`\`bash
./enggpt2-manager.command --start --model 4bit --think --temp 0.1
\`\`\`

Alternative via variabili ambiente:

\`\`\`bash
THINKING_ENABLED=true SERVER_TEMP=0.1 ./enggpt2-manager.command --start --model 4bit
\`\`\`

## Stop

\`\`\`bash
./enggpt2-manager.command --stop
\`\`\`

Ferma:

- server MLX sulla porta 8080
- container Docker \`open-webui\`

## Stato

\`\`\`bash
./enggpt2-manager.command --status
\`\`\`

Mostra:

- cartella progetto
- virtual environment
- variante selezionata
- modello locale
- alias modello
- server MLX
- Docker
- container Open WebUI

## Cartelle create

\`\`\`text
$PROJECT_DIR
$VENV_DIR
~/models/enggpt2-mlx-4bit
~/models/enggpt2-mlx-8bit
~/models/enggpt2-mlx-16bit
\`\`\`

## Modello corrente

Variante installata/gestita dall'ultimo comando:

\`\`\`text
$MODEL_VARIANT
\`\`\`

Repository:

\`\`\`text
$MODEL_REPO
\`\`\`

Alias:

\`\`\`text
$MODEL_ALIAS
\`\`\`

## Model ID in Open WebUI

Se Open WebUI chiede il model id, usare l’alias locale della variante avviata:

\`\`\`text
~/models/enggpt2-mlx-4bit
~/models/enggpt2-mlx-8bit
~/models/enggpt2-mlx-16bit
\`\`\`

In alcuni casi Open WebUI potrebbe richiedere il path assoluto, ad esempio:

\`\`\`text
/Users/NOMEUTENTE/models/enggpt2-mlx-4bit
\`\`\`

## Test API

Dopo \`--start\`, si può testare il server con:

\`\`\`bash
curl http://127.0.0.1:8080/v1/chat/completions \\
  -H "Content-Type: application/json" \\
  -d '{
    "model": "'$HOME'/models/enggpt2-mlx-4bit",
    "messages": [
      {
        "role": "user",
        "content": "Spiegami in italiano, in due frasi, che cos è un modello Mixture of Experts."
      }
    ],
    "temperature": 0.1,
    "max_tokens": 160
  }'
\`\`\`

Per 8bit o 16bit cambia il campo \`model\`.

## Note importanti

Il modello richiede il supporto custom a:

\`\`\`text
model_type = enggpt_moe
\`\`\`

Per questo lo script installa il fork:

\`\`\`text
https://github.com/robertobissanti/mlx-lm-enggpt
\`\`\`

Per rendere l'installazione riproducibile su un altro computer, lo script usa
un commit specifico del fork:

\`\`\`text
$PATCHED_MLX_REF
\`\`\`

Il modello non è attualmente utilizzabile direttamente con Ollama, perché non esiste una conversione GGUF supportata da \`llama.cpp\`.

LM Studio potrebbe non caricarlo se il suo backend MLX non supporta \`enggpt_moe\`.

## Parametri server MLX

Lo script avvia il server con parametri prudenti. I valori di thinking e temperatura
possono essere modificati con \`--think\` e \`--temp\`:

\`\`\`bash
--chat-template-args '{"enable_thinking": $THINKING_ENABLED}'
--temp $DEFAULT_TEMP
--top-p 0.9
--max-tokens 2048
--decode-concurrency 1
--prompt-concurrency 1
\`\`\`

Questi parametri sono pensati per uso chat stabile.

## Log

Log del server MLX:

\`\`\`text
$MLX_LOG
\`\`\`
EOF
}

start_mlx_server() {
  echo ""
  echo "Avvio server MLX se non già attivo..."
  echo "Variante: $MODEL_VARIANT ($MODEL_DESCRIPTION)"
  echo "Alias: $MODEL_ALIAS"
  echo "Thinking: $THINKING_ENABLED"
  echo "Temperature: $DEFAULT_TEMP"

  if lsof -iTCP:$MLX_PORT -sTCP:LISTEN >/dev/null 2>&1; then
    echo "Server MLX già attivo sulla porta $MLX_PORT."
    echo "Se vuoi cambiare modello, thinking o temperatura, ferma prima il server:"
    echo "  $SCRIPT_CMD --stop"
    return
  fi

  if [ ! -d "$VENV_DIR" ]; then
    echo "Ambiente non trovato. Esegui prima:"
    echo "  $SCRIPT_CMD --install --model $MODEL_VARIANT"
    exit 1
  fi

  if [ ! -f "$MODEL_DIR/config.json" ]; then
    echo "Modello non trovato per variante $MODEL_VARIANT."
    echo "Esegui prima:"
    echo "  $SCRIPT_CMD --install --model $MODEL_VARIANT"
    exit 1
  fi

  create_model_alias

  echo "Avvio server MLX in background..."
  cd "$PROJECT_DIR"
  source "$VENV_DIR/bin/activate"

  nohup python -m mlx_lm server \
    --model "$MODEL_ALIAS" \
    --host "$MLX_HOST" \
    --port "$MLX_PORT" \
    --trust-remote-code \
    --chat-template-args "$CHAT_TEMPLATE_ARGS" \
    --temp "$DEFAULT_TEMP" \
    --top-p "$DEFAULT_TOP_P" \
    --max-tokens "$DEFAULT_MAX_TOKENS" \
    --decode-concurrency 1 \
    --prompt-concurrency 1 \
    > "$MLX_LOG" 2>&1 &

  echo "Log server MLX:"
  echo "$MLX_LOG"

  echo "Attendo che il server MLX risponda..."
  for i in {1..90}; do
    if curl -s "http://$MLX_HOST:$MLX_PORT/v1/models" >/dev/null 2>&1; then
      echo "Server MLX pronto."
      return
    fi

    sleep 2
  done

  echo "ERRORE: il server MLX non ha risposto."
  echo "Ultime righe del log:"
  tail -n 80 "$MLX_LOG" || true
  exit 1
}

start_openwebui() {
  echo ""
  echo "Avvio Open WebUI..."

  start_docker_if_needed

  if docker ps --format '{{.Names}}' | grep -q "^${OPEN_WEBUI_CONTAINER}$"; then
    echo "Open WebUI già in esecuzione."
  elif docker ps -a --format '{{.Names}}' | grep -q "^${OPEN_WEBUI_CONTAINER}$"; then
    echo "Open WebUI esiste ma è fermo. Lo avvio..."
    docker start "$OPEN_WEBUI_CONTAINER" >/dev/null
  else
    echo "Creo e avvio Open WebUI..."
    docker run -d \
      --name "$OPEN_WEBUI_CONTAINER" \
      -p "$OPEN_WEBUI_PORT:8080" \
      -e WEBUI_AUTH=false \
      -e OPENAI_API_BASE_URL=http://host.docker.internal:$MLX_PORT/v1 \
      -e OPENAI_API_KEY=dummy \
      -v open-webui:/app/backend/data \
      --restart unless-stopped \
      ghcr.io/open-webui/open-webui:main >/dev/null
  fi

  echo "Attendo Open WebUI..."

  for i in {1..60}; do
    if curl -s "http://localhost:$OPEN_WEBUI_PORT" >/dev/null 2>&1; then
      echo "Open WebUI pronto."
      break
    fi

    sleep 2
  done

  open "http://localhost:$OPEN_WEBUI_PORT/"
}

stop_all() {
  print_header

  echo "Fermo server MLX sulla porta $MLX_PORT..."
  PID=$(lsof -tiTCP:$MLX_PORT -sTCP:LISTEN || true)

  if [ -n "$PID" ]; then
    kill $PID
    echo "Server MLX fermato. PID: $PID"
  else
    echo "Nessun server MLX attivo sulla porta $MLX_PORT."
  fi

  echo ""
  echo "Fermo Open WebUI..."
  if command -v docker >/dev/null 2>&1; then
    docker stop "$OPEN_WEBUI_CONTAINER" >/dev/null 2>&1 && echo "Open WebUI fermato." || echo "Open WebUI non attivo o non trovato."
  else
    echo "Docker non disponibile."
  fi

  echo ""
  echo "Fatto."
}

show_status() {
  print_header

  echo "Selected model variant:"
  echo "  $MODEL_VARIANT ($MODEL_DESCRIPTION)"

  echo ""
  echo "Runtime options:"
  echo "  thinking: $THINKING_ENABLED"
  echo "  temperature: $DEFAULT_TEMP"

  echo ""
  echo "Project dir:"
  echo "  $PROJECT_DIR"

  echo ""
  echo "Venv:"
  if [ -x "$VENV_DIR/bin/python" ]; then
    echo "  OK: $VENV_DIR"
  else
    echo "  Missing: $VENV_DIR"
  fi

  echo ""
  echo "Model repo:"
  echo "  $MODEL_REPO"

  echo ""
  echo "Model:"
  if [ -f "$MODEL_DIR/config.json" ]; then
    echo "  OK: $MODEL_DIR"
  else
    echo "  Missing: $MODEL_DIR"
  fi

  echo ""
  echo "Model alias:"
  if [ -e "$MODEL_ALIAS" ]; then
    echo "  OK: $MODEL_ALIAS"
  else
    echo "  Missing: $MODEL_ALIAS"
  fi

  echo ""
  echo "MLX server:"
  if lsof -iTCP:$MLX_PORT -sTCP:LISTEN >/dev/null 2>&1; then
    echo "  Running on port $MLX_PORT"
  else
    echo "  Not running"
  fi

  echo ""
  echo "Docker:"
  if docker info >/dev/null 2>&1; then
    echo "  Running"
  else
    echo "  Not running"
  fi

  echo ""
  echo "Open WebUI container:"
  if docker ps --format '{{.Names}}' 2>/dev/null | grep -q "^${OPEN_WEBUI_CONTAINER}$"; then
    echo "  Running"
  elif docker ps -a --format '{{.Names}}' 2>/dev/null | grep -q "^${OPEN_WEBUI_CONTAINER}$"; then
    echo "  Exists but stopped"
  else
    echo "  Missing"
  fi

  echo ""
  echo "Open WebUI URL:"
  echo "  http://localhost:$OPEN_WEBUI_PORT/"
}

install_all() {
  print_header
  echo "Selected model: $MODEL_VARIANT ($MODEL_DESCRIPTION)"
  echo "Thinking: $THINKING_ENABLED"
  echo "Temperature: $DEFAULT_TEMP"
  echo ""

  require_apple_silicon_warning
  install_xcode_clt_if_needed
  install_homebrew_if_needed
  install_python_git_if_needed
  install_docker_if_needed
  start_docker_if_needed
  create_project_and_venv
  install_python_packages
  download_model_if_needed
  create_model_alias
  create_helper_scripts
  create_readme

  echo ""
  echo "============================================================"
  echo " Installazione completata."
  echo "============================================================"
  echo ""
  echo "Modello installato:"
  echo "  $MODEL_VARIANT ($MODEL_DESCRIPTION)"
  echo ""
  echo "Ora puoi avviare tutto con:"
  echo "  $SCRIPT_CMD --start --model $MODEL_VARIANT"
  echo ""
  echo "README creato:"
  echo "  $README_FILE"
  echo ""
}

start_all() {
  print_header
  echo "Selected model: $MODEL_VARIANT ($MODEL_DESCRIPTION)"
  echo "Thinking: $THINKING_ENABLED"
  echo "Temperature: $DEFAULT_TEMP"
  echo ""

  if [ ! -d "$VENV_DIR" ]; then
    echo "Ambiente non trovato. Esegui prima:"
    echo "  $SCRIPT_CMD --install --model $MODEL_VARIANT"
    exit 1
  fi

  start_docker_if_needed
  start_mlx_server
  start_openwebui

  echo ""
  echo "============================================================"
  echo " Avvio completato."
  echo "============================================================"
  echo ""
  echo "Variante modello:"
  echo "  $MODEL_VARIANT ($MODEL_DESCRIPTION)"
  echo ""
  echo "Runtime:"
  echo "  thinking: $THINKING_ENABLED"
  echo "  temperature: $DEFAULT_TEMP"
  echo ""
  echo "MLX server:"
  echo "  http://127.0.0.1:$MLX_PORT/v1"
  echo ""
  echo "Open WebUI:"
  echo "  http://localhost:$OPEN_WEBUI_PORT/"
  echo ""
  echo "Model id da usare se richiesto:"
  echo "  $MODEL_ALIAS"
  echo ""
}

parse_args "$@"

case "$ACTION" in
  --install)
    install_all
    ;;
  --start)
    start_all
    ;;
  --stop)
    stop_all
    ;;
  --status)
    show_status
    ;;
  --help|-h|"")
    usage
    ;;
  *)
    echo "Opzione non riconosciuta: $ACTION"
    usage
    exit 1
    ;;
esac
