# borabot-fonte

Fonte correspondente do **Bora.Bot** (`https://app.bora.bot` e o app de Mac Bora.Bot), uma versão
modificada do [agentes.chat](https://github.com/agentes-chat/agentes-chat). Não é o agentes.chat oficial
nem tem o endosso da AGENTESCHAT, LLC.

*Corresponding source of Bora.Bot, a modified version of agentes.chat, offered under the GNU AGPL-3.0-only.*

## O que roda

O Bora.Bot é o código do upstream numa tag, sem recompilar o servidor, mais as mudanças deste repositório:

| Parte | Base no upstream | Mudança |
|---|---|---|
| Servidor e web (`app.bora.bot`) | tag `v0.1.19`, commit `28b94aa09435ad80267b0a16078c93586b412fc0`; imagem `ghcr.io/agentes-chat/agentes:0.1.19@sha256:2709389a58a32e37bc82ea02fdcf07df1d62f0fdc460d6dcadf2ac724e31cd0d` | `marca/` |
| App de Mac | `apps/desktop` da mesma tag | `desktop/` |

## Marca (servidor e web)

`marca/marca.mjs` copia os arquivos da imagem acima, troca nome, ícones, textos e tema, e grava a cópia
numa pasta. Roda dentro da própria imagem (ela tem Bun):

```sh
bun /marca/marca.mjs --origem /app --destino /out --nome "Bora.Bot" --url https://app.bora.bot
```

O serviço do app usa `WEB_DIR=/out/web` e monta só leitura `/out/email` em
`/app/packages/engine/src/email` e `/out/server/packages/engine/src/email.ts` em
`/app/packages/engine/src/email.ts`. O comentário no início de `marca/marca.mjs` descreve cada troca.

## App de Mac

```sh
desktop/aplicar.sh v0.1.19          # monta o apps/desktop da tag numa pasta nova, com a marca
desktop/construir.sh <pasta>        # build universal (Tauri), assinatura e conferências
```

A assinatura e a notarização usam a identidade Developer ID do publicador; sem ela, o `construir.sh`
assina ad hoc. O comentário no início de cada script descreve os passos.

## Licença e atribuição

- GNU AGPL-3.0-only ([LICENSE](./LICENSE)), nos termos do [NOTICE](./NOTICE) do upstream, sem alteração.
- Todos os apps mostram no Sobre: "Based on agentes.chat by AGENTESCHAT, LLC (https://agentes.chat)".
- "agentes", "agentes.chat" e o logo do agentes são marcas da AGENTESCHAT, LLC
  ([TRADEMARKS.md](https://github.com/agentes-chat/agentes-chat/blob/main/TRADEMARKS.md)). O Bora.Bot usa
  nome e logo próprios.
- Modificações: os arquivos de `marca/` e `desktop/`, cada versão com a data no histórico deste repositório.
