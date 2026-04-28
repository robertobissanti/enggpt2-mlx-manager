# EngGPT2 MLX OpenWebUI Manager

## Autore e licenza

Autore: Roberto Bissanti

Email: roberto.bissanti@gmail.com

Data di creazione: 2026-04-27

Licenza: GNU General Public License v2.0 only (GPL-2.0-only)

Copyright (C) 2026 Roberto Bissanti

Questo pacchetto contiene uno script macOS per installare e avviare **EngGPT2-16B-A3B** con:

- fork patched di `mlx-lm` con supporto `enggpt_moe`
- modelli MLX da Hugging Face
- server locale OpenAI-compatible
- Open WebUI via Docker

## File

```text
enggpt2-manager.command
README.md
```

## Varianti supportate

Lo script supporta tre varianti:

| Variante | Repo Hugging Face | Alias locale | Uso consigliato |
|---|---|---|---|
| `4bit` | `robertobissanti/EngGPT2-16B-A3B-MLX-4bit` | `~/models/enggpt2-mlx-4bit` | consigliata |
| `8bit` | `robertobissanti/EngGPT2-16B-A3B-MLX-8bit` | `~/models/enggpt2-mlx-8bit` | più pesante |
| `16bit` | `robertobissanti/EngGPT2-16B-A3B-MLX` | `~/models/enggpt2-mlx-16bit` | non quantizzata |

La 4bit è la variante più pratica per uso locale su Apple Silicon.

## Requisiti

- Mac Apple Silicon
- macOS recente
- connessione internet
- spazio disco libero:
  - 4bit: circa 15 GB solo modello
  - 8bit: circa 20 GB solo modello
  - 16bit: circa 29 GB solo modello

Lo script installa automaticamente, se mancanti:

- Xcode Command Line Tools
- Homebrew
- Python 3.12
- Git
- Docker Desktop
- pacchetti Python necessari
- modello selezionato
- Open WebUI Docker container

## Installazione

Rendi eseguibile lo script:

```bash
chmod +x enggpt2-manager.command
```

Installa la 4bit:

```bash
./enggpt2-manager.command --install --model 4bit
```

Installa la 8bit:

```bash
./enggpt2-manager.command --install --model 8bit
```

Installa la 16bit/non quantizzata:

```bash
./enggpt2-manager.command --install --model 16bit
```

## Avvio

Avvia la 4bit:

```bash
./enggpt2-manager.command --start --model 4bit
```

Avvia la 8bit:

```bash
./enggpt2-manager.command --start --model 8bit
```

Avvia la 16bit:

```bash
./enggpt2-manager.command --start --model 16bit
```

Lo script avvia:

- Docker Desktop, se necessario
- server MLX su `http://127.0.0.1:8080/v1`
- Open WebUI su `http://localhost:3000/`

La pagina web viene aperta automaticamente.

## Opzioni runtime

Abilita il thinking del modello nel chat template:

```bash
./enggpt2-manager.command --start --model 4bit --think
```

Imposta esplicitamente thinking on/off:

```bash
./enggpt2-manager.command --start --model 4bit --think true
./enggpt2-manager.command --start --model 4bit --think false
./enggpt2-manager.command --start --model 4bit --no-think
```

Imposta la temperatura di default del server MLX:

```bash
./enggpt2-manager.command --start --model 4bit --temp 0.1
```

Combina thinking e temperatura:

```bash
./enggpt2-manager.command --start --model 4bit --think --temp 0.1
```

## Stop

```bash
./enggpt2-manager.command --stop
```

Ferma:

- server MLX sulla porta 8080
- container Docker `open-webui`

## Stato

```bash
./enggpt2-manager.command --status
```

Mostra:

- variante selezionata
- cartella progetto
- virtual environment
- modello locale
- alias modello
- server MLX
- Docker
- container Open WebUI

## Variabile di ambiente

In alternativa a `--model`, puoi usare:

```bash
MODEL_VARIANT=8bit ./enggpt2-manager.command --start
THINKING_ENABLED=true SERVER_TEMP=0.1 ./enggpt2-manager.command --start --model 4bit
```

Valori ammessi:

```text
4bit
8bit
16bit
```

## Cartelle create

```text
~/dev/EngGPT2
~/dev/EngGPT2/.venv-enggpt-mlx
~/dev/EngGPT2/EngGPT2-16B-A3B-MLX-4bit
~/dev/EngGPT2/EngGPT2-16B-A3B-MLX-8bit
~/dev/EngGPT2/EngGPT2-16B-A3B-MLX
~/models/enggpt2-mlx-4bit
~/models/enggpt2-mlx-8bit
~/models/enggpt2-mlx-16bit
```

## Model ID in Open WebUI

Se Open WebUI chiede il model id, usa l’alias locale della variante avviata:

```text
/Users/NOMEUTENTE/models/enggpt2-mlx-4bit
/Users/NOMEUTENTE/models/enggpt2-mlx-8bit
/Users/NOMEUTENTE/models/enggpt2-mlx-16bit
```

## Test API

Dopo `--start`, puoi testare il server con:

```bash
curl http://127.0.0.1:8080/v1/chat/completions \
  -H "Content-Type: application/json" \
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
```

Per 8bit o 16bit cambia il campo `model`.

## Note importanti

Il modello richiede il supporto custom a:

```text
model_type = enggpt_moe
```

Per questo lo script installa il fork:

```text
https://github.com/robertobissanti/mlx-lm-enggpt
```

Per rendere l’installazione riproducibile su un altro computer, lo script usa
un commit specifico del fork:

```text
cc7fba24e6d1599968f98b5b40fb58cc8906f222
```

Il modello non è attualmente utilizzabile direttamente con Ollama, perché non esiste una conversione GGUF supportata da `llama.cpp`.

LM Studio potrebbe non caricarlo se il suo backend MLX non supporta `enggpt_moe`.

## Parametri server MLX

Lo script avvia il server con parametri prudenti. Thinking e temperatura si possono
modificare con `--think` e `--temp`:

```bash
--chat-template-args '{"enable_thinking": false}'
--temp 0.2
--top-p 0.9
--max-tokens 2048
--decode-concurrency 1
--prompt-concurrency 1
```

Questi parametri sono pensati per uso chat stabile.

## Log

Log del server MLX:

```text
~/Library/Logs/EngGPT2/mlx-server.log
```
