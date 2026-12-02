// Tema de chat de trabalho (marca/tema.css) sobre o dist da imagem pinada; o marca.mjs chama daqui. README, "Marca".
//
// - O CSS vai como assets/bora-tema-<hash>.css (o nome muda com o conteúdo: /assets/* sai com cache imutável) e entra
//   num <link> logo antes do </body> do index.html: depois de todo CSS do app no documento, inclusive o dos chunks que
//   o Vite põe no fim do <head> ao carregar uma tela, e ganha deles em especificidade igual. O CSP do app
//   (apps/server/src/app.ts, APP_CSP) não restringe style-src.
// - Âncoras: cada classe e cada variável do upstream que o tema.css usa tem de existir no CSS do dist, e cada atributo
//   data-* no CSS ou no JS; a ausência de uma é falha (o upstream renomeou). Variáveis --bora-* são do próprio tema.
// - Padrão sem bolhas (TRECHOS_TEMA): DM e canal de workspace pessoal abrem em linhas planas (`left`) para quem não
//   escolheu um estilo. Quem escolheu em Configurações fica com o dele (chatLookOf usa a escolha antes do padrão).
// - Sem pixel (TRECHOS_TEMA, com o CSS do tema): o agente da home do Código no modo plano (o avatar, sem os cubos em
//   WebGL), o cursor do agente numa seta lisa, no lugar da seta em grade, e o "Trocar a sua foto" do fim do onboarding
//   abrindo o envio de foto, não o editor do retrato em pixels.
// - Tema claro por padrão, como num chat de trabalho (BOOT_DE -> BOOT_PARA no index.html e os trechos do chunk theme):
//   quem não escolheu abre no claro, não no do sistema. "Sistema" passa a ser guardado ("system" em agentes.theme)
//   para continuar valendo; antes, escolhê-lo apagava a chave, o que agora daria claro.
import { createHash } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';

export const TEMA_CSS = fileURLToPath(new URL('./tema.css', import.meta.url));
export const MARCA_TEMA = 'data-marca="tema"';
const PROPRIA = /^--bora-/;

// Trechos de packages/client/src/lib/chat-look.ts, apps/web/src/lib/theme.tsx, apps/web/src/components/code/CodeHomeAgent.tsx
// e apps/web/src/components/browser/AgentCursor.tsx, cada um exatamente 1 vez nos .js (como trechosFront).
export const TRECHOS_TEMA = [
  {
    id: 'dm-sem-bolhas',
    fonte: 'packages/client/src/lib/chat-look.ts (chatLookOf: dmStyle ?? DEFAULT_DM_STYLE)',
    padrao: /\.dmStyle\?\?`bubbles`/g,
    troca: () => '.dmStyle??`left`',
  },
  {
    id: 'canal-pessoal-sem-bolhas',
    fonte: 'packages/client/src/lib/chat-look.ts (defaultChannelStyle: PERSONAL_CHANNEL_STYLE)',
    padrao: /([\w$]+)=\(([\w$]+)=!1,([\w$]+)=`web`\)=>\2\?[\w$]+:\3===`phone`\?([\w$]+):([\w$]+)(?=;function)/g,
    troca: (_, funcao, pessoal, superficie, celular, web) => `${funcao}=(${pessoal}=!1,${superficie}=\`web\`)=>${superficie}===\`phone\`?${celular}:${web}`,
  },
  {
    id: 'tema-claro-por-padrao',
    fonte: 'apps/web/src/lib/theme.tsx (readPreference: sem escolha salva, "system")',
    arquivo: /^assets\/theme-[\w-]{8}\.js$/,
    padrao: /return ([\w$]+)===`light`\|\|\1===`dark`\?\1:`system`\}/g,
    troca: (_, e) => `return ${e}===\`light\`||${e}===\`dark\`||${e}===\`system\`?${e}:\`light\`}`,
  },
  {
    id: 'tema-sistema-guardado',
    fonte: 'apps/web/src/lib/theme.tsx (setPreference: "system" apagava a chave)',
    arquivo: /^assets\/theme-[\w-]{8}\.js$/,
    padrao: /([\w$]+)===`system`\?([\w$]+)\.remove\(([\w$]+)\.theme\):\2\.set\(\3\.theme,\1\)/g,
    troca: (_, e, armazenamento, chaves) => `${armazenamento}.set(${chaves}.theme,${e})`,
  },
  {
    id: 'codigo-agente-plano',
    fonte: 'apps/web/src/components/code/CodeHomeAgent.tsx (CodeHomeAgent: sem voxelView, o modo plano)',
    padrao: /let ([\w$]+)=[\w$]+\([\w$]+,[\w$]+,\{width:[\w$]+,height:[\w$]+,unit:[\w$]+,dither:[\w$]+,rest:[\w$]+\}\);if\(!\1\)\{([\w$]+)\(!0\);return\}/g,
    troca: (original, _vista, plano) => `${plano}(!0);return;${original}`,
  },
  {
    id: 'cursor-seta-lisa',
    fonte: 'apps/web/src/components/browser/AgentCursor.tsx (CursorMark: AGENT_ARROW em <rect> com crispEdges)',
    padrao: /\(0,([\w$]+)\.jsx\)\(`svg`,\{width:`16`,height:`24`,viewBox:`0 0 8 12`,shapeRendering:`crispEdges`,role:`presentation`,children:[\w$]+\.flatMap\([\w$]+\)\}\)/g,
    troca: (_, jsx) => `(0,${jsx}.jsx)(\`svg\`,{width:\`16\`,height:\`24\`,viewBox:\`0 0 8 12\`,role:\`presentation\`,children:(0,${jsx}.jsx)(\`path\`,{className:\`brw-cur__body\`,d:\`${SETA_LISA}\`,style:{stroke:\`var(--site-paper)\`,strokeWidth:0.9,strokeLinejoin:\`round\`}})})`,
  },
  {
    id: 'foto-sem-retrato-pixel',
    fonte: 'apps/web/src/pages/onboarding/CelebrateStep.tsx ("Trocar a sua foto": setBuilding -> o setUploading do onUploadPhoto)',
    padrao: /icon:`smile`,onClick:\(\)=>([\w$]+)\(!0\)(?=,children:[\w$]+\(`onboarding\.celebrate\.yourPhoto`\)[\s\S]{0,200}?onUploadPhoto:\(\)=>\{\1\(!1\),([\w$]+)\(!0\)\})/g,
    troca: (_, _editor, envio) => `icon:\`smile\`,onClick:()=>${envio}(!0)`,
  },
];
// A seta do cursor do agente, no viewBox 8x12 da de grade (ponta no canto de cima), com a borda clara dela no stroke.
export const SETA_LISA = 'M.6 .6V10.3L2.9 8.2L4.4 11.3L5.8 10.7L4.3 7.6H7.3Z';

export async function lerTema(caminho = TEMA_CSS) {
  const bytes = await readFile(caminho);
  const hash = createHash('sha256').update(bytes).digest('base64url').slice(0, 8);
  return { bytes, css: bytes.toString('utf8'), arquivo: `assets/bora-tema-${hash}.css` };
}

// O que o tema usa do upstream: classes e atributos dos seletores, variáveis lidas ou escritas.
export function ancorasTema(css) {
  const semComentarios = css.replace(/\/\*[\s\S]*?\*\//g, '');
  const seletores = semComentarios.replace(/\{[^{}]*\}/g, '{}');
  const unicos = (lista) => [...new Set(lista)].sort();
  return {
    classes: unicos([...seletores.matchAll(/\.(-?[A-Za-z_][\w-]*)/g)].map((m) => m[1])),
    atributos: unicos([...seletores.matchAll(/\[(data-[\w-]+)/g)].map((m) => m[1])),
    variaveis: unicos([...semComentarios.matchAll(/(--[\w-]+)/g)].map((m) => m[1]).filter((v) => !PROPRIA.test(v))),
  };
}

// Conjuntos do que falta achar; riscarAncoras tira o que aparece em cada arquivo do dist.
export function pendentesTema(css) {
  const { classes, atributos, variaveis } = ancorasTema(css);
  return { classes: new Set(classes), atributos: new Set(atributos), variaveis: new Set(variaveis), total: classes.length + atributos.length + variaveis.length };
}

const fimDeNome = /[\w-]/;
function contem(texto, nome) {
  for (let i = texto.indexOf(nome); i !== -1; i = texto.indexOf(nome, i + 1)) {
    if (!fimDeNome.test(texto[i + nome.length] ?? '')) return true;
  }
  return false;
}

export function riscarAncoras(pendentes, texto, ehCss) {
  if (ehCss) {
    for (const classe of pendentes.classes) if (contem(texto, `.${classe}`)) pendentes.classes.delete(classe);
    for (const variavel of pendentes.variaveis) if (contem(texto, variavel)) pendentes.variaveis.delete(variavel);
  }
  for (const atributo of pendentes.atributos) if (contem(texto, atributo)) pendentes.atributos.delete(atributo);
}

export function faltasTema(pendentes) {
  return [
    ...[...pendentes.classes].map((c) => `classe .${c}`),
    ...[...pendentes.variaveis].map((v) => `variável ${v}`),
    ...[...pendentes.atributos].map((a) => `atributo ${a}`),
  ];
}

// O script de boot do index.html (antes do app) que escolhe o data-theme: sem escolha salva seguia o sistema.
export const BOOT_DE = 'if (t !== "light" && t !== "dark") t = matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light";';
export const BOOT_PARA = 'if (t === "system") t = matchMedia("(prefers-color-scheme: dark)").matches ? "dark" : "light"; else if (t !== "dark") t = "light";';

// O <link> de uma folha (marcada por `marca`) antes do único </body>; ligarTema é o do tema.
export function ligarFolha(html, href, marca) {
  if (html.includes(marca)) return { html, estado: 'já presente' };
  const corpos = html.split('</body>').length - 1;
  if (corpos !== 1) return { html, estado: `${corpos} </body>, esperado 1` };
  return { html: html.replace('</body>', () => `  <link rel="stylesheet" href="/${href}" ${marca} />\n  </body>`), estado: 'ligado' };
}

// O <link> do tema e o boot no claro por padrão (BOOT_DE exatamente 1 vez).
export function ligarTema(html, href) {
  const ligado = ligarFolha(html, href, MARCA_TEMA);
  if (ligado.estado !== 'ligado') return ligado;
  const boots = html.split(BOOT_DE).length - 1;
  if (boots !== 1) return { html, estado: `boot do tema achado ${boots} vezes, esperado 1` };
  return { html: ligado.html.replace(BOOT_DE, () => BOOT_PARA), estado: 'ligado' };
}
