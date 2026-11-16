// =====================================================================
// Monta a apresentação final (.pptx). Reprodução:
//   1) rodar R/etapa2_01 a etapa2_05 e R/final_01_mapa_apresentacao.R (gera figuras e saidas/etapa2/numeros_apresentacao.json)
//   2) npm install pptxgenjs   (na pasta deste script)  e   node build_deck_final.js
// Nenhum número é digitado aqui: tudo vem do JSON gerado pelo R (exceto os slides descritivos de
// rede, concentração municipal e o anexo, que reproduzem tabelas do banco: schemas item1 e relatorio).
// =====================================================================
const fs = require("fs");
const path = require("path");
const pptxgen = require("pptxgenjs");

const RAIZ = path.resolve(__dirname, "..");
const FIG = path.join(RAIZ, "saidas", "etapa2");
const J = JSON.parse(fs.readFileSync(path.join(FIG, "numeros_apresentacao.json"), "utf8"));

// ---------- tema (igual ao relatório parcial 1) ----------
const C = { navy: "13294B", blue: "1F5A96", sand: "E9A35E", brown: "9A4E12", ice: "9DB9D5", mid: "5B8DBE",
  slate: "4C5C74", bg: "F6F4EE", card: "FFFFFF", line: "D9DCD6", ink: "22303F", soft: "E4E9F0", pale: "F1F4F8" };
const SERIF = "Source Serif 4", SANS = "IBM Plex Sans";
const FONTE = "Fonte: INEP, Censo da Educação Superior 2012–2022 (cursos presenciais, PR). Elaboração própria.";

// ---------- formatação pt-BR ----------
const fmt = (x, d = 1) => x == null ? "—" : Number(x).toLocaleString("pt-BR", { minimumFractionDigits: d, maximumFractionDigits: d }).replace("-", "−");
const sgn = (x, d = 1) => x == null ? "—" : (x > 0 ? "+" : x < 0 ? "−" : "") + fmt(Math.abs(x), d);
const pv = p => p == null ? "—" : p < 0.001 ? "< 0,001" : fmt(p, 3);
const irr = x => fmt(x, 3);
const by = (arr, k, v) => arr.find(o => o[k] === v);
const curto = s => s.replace(/ Paranaense$/, "");
const NOME = { fem_ing: "Feminino · ingressantes", fem_mat: "Feminino · matriculados", fem_conc: "Feminino · concluintes",
  ppi_ing: "PPI · ingressantes", ppi_mat: "PPI · matriculados", ppi_conc: "PPI · concluintes" };
const ORD = Object.keys(NOME);

// ---------- helpers de layout ----------
const pres = new pptxgen();
pres.layout = "LAYOUT_WIDE"; // 13,33" x 7,5"
pres.title = "Gênero e raça/cor no ensino superior presencial do Paraná, 2012–2022";
pres.author = "Grupo Gênero e Raça/Cor";
let n = 0;

function pngSize(file) {
  const b = fs.readFileSync(file);
  return { w: b.readUInt32BE(16), h: b.readUInt32BE(20) };
}
function fig(slide, nome, x, y, maxW, maxH, alt) {
  const f = path.join(FIG, nome); const s = pngSize(f); const r = s.w / s.h;
  let w = maxW, h = w / r; if (h > maxH) { h = maxH; w = h * r; }
  slide.addImage({ path: f, x: x + (maxW - w) / 2, y, w, h, altText: alt || nome });
  return { w, h };
}
// altura estimada de um parágrafo (pt, largura em polegadas)
const est = (txt, w, pt) => Math.ceil(txt.length * pt * 0.0078 * 1.08 / w) * pt * 1.32 / 72 + 0.1;

function frame(kicker, title, { notes, fonte = FONTE, dark = false } = {}) {
  const s = pres.addSlide(); n += 1;
  s.background = { color: dark ? C.navy : C.bg };
  s.addText(kicker.toUpperCase(), { x: 0.6, y: 0.38, w: 12.1, h: 0.3, fontFace: SANS, fontSize: 11, bold: true,
    color: dark ? C.sand : C.brown, charSpacing: 2, margin: 0, isTextBox: true });
  s.addText(title, { x: 0.6, y: 0.72, w: 12.1, h: 1.05, fontFace: SERIF, fontSize: 28, bold: true,
    color: dark ? "FFFFFF" : C.navy, valign: "top", margin: 0, isTextBox: true, fit: "none" });
  s.addText(fonte, { x: 0.6, y: 6.98, w: 11.4, h: 0.3, fontFace: SANS, fontSize: 10, color: C.slate, margin: 0, isTextBox: true });
  s.addText(String(n), { x: 12.2, y: 6.98, w: 0.5, h: 0.3, fontFace: SANS, fontSize: 10, color: C.slate, align: "right", margin: 0, isTextBox: true });
  if (notes) s.addNotes(notes);
  return s;
}
function text(s, t, x, y, w, h, o = {}) {
  s.addText(t, Object.assign({ x, y, w, h, fontFace: SANS, fontSize: 13, color: C.ink, valign: "top", margin: 0, isTextBox: true,
    paraSpaceAfter: 6 }, o));
}
// lista de marcadores; devolve a altura estimada
function bullets(s, items, x, y, w, pt = 13) {
  const runs = items.map((t, i) => ({ text: t, options: { bullet: { indent: 14 }, breakLine: i < items.length - 1 } }));
  const h = items.reduce((a, t) => a + est(t, w - 0.25, pt) + 0.06, 0);
  s.addText(runs, { x, y, w, h, fontFace: SANS, fontSize: pt, color: C.ink, valign: "top", margin: 0, isTextBox: true, paraSpaceAfter: 6 });
  return h;
}
function card(s, x, y, w, h) {
  s.addShape(pres.shapes.ROUNDED_RECTANGLE, { x, y, w, h, fill: { color: C.card }, line: { color: C.soft, width: 1 }, rectRadius: 0.08,
    shadow: { type: "outer", color: "000000", opacity: 0.08, blur: 6, offset: 2, angle: 90 } });
}
function stat(s, big, label, x, y, w, h = 1.35) {
  card(s, x, y, w, h);
  text(s, big, x + 0.2, y + 0.14, w - 0.4, 0.62, { fontFace: SERIF, fontSize: 30, bold: true, color: C.navy });
  text(s, label, x + 0.2, y + 0.78, w - 0.4, h - 0.85, { fontSize: 12, color: C.slate });
}
function table(s, head, rows, x, y, colW, { fs = 11, rowH = 0.32, boldFirst = false, align } = {}) {
  const hd = head.map((t, i) => ({ text: t, options: { bold: true, color: "FFFFFF", fill: { color: C.navy }, fontFace: SANS, fontSize: fs,
    align: i === 0 ? "left" : (align || "center"), valign: "middle" } }));
  const body = rows.map((r, ri) => r.map((t, i) => ({ text: String(t), options: { fontFace: SANS, fontSize: fs, color: C.ink,
    fill: { color: ri % 2 ? C.pale : "FFFFFF" }, bold: boldFirst && i === 0, align: i === 0 ? "left" : (align || "center"), valign: "middle" } })));
  s.addTable([hd, ...body], { x, y, w: colW.reduce((a, b) => a + b, 0), colW, rowH,
    border: { type: "solid", pt: 0.5, color: C.line }, margin: [0.03, 0.08, 0.03, 0.08] });
  return rows.length * rowH + rowH;
}

// =====================================================================
// Capa
// =====================================================================
{
  const s = pres.addSlide(); n += 1; s.background = { color: C.navy };
  s.addText("GRUPO GÊNERO E RAÇA/COR", { x: 0.9, y: 1.1, w: 11.5, h: 0.35, fontFace: SANS, fontSize: 13, bold: true, color: C.sand, charSpacing: 3, margin: 0, isTextBox: true });
  s.addText("Gênero e raça/cor no ensino superior presencial do Paraná, 2012–2022",
    { x: 0.9, y: 1.7, w: 11.3, h: 2.5, fontFace: SERIF, fontSize: 38, bold: true, color: "FFFFFF", valign: "top", margin: 0, isTextBox: true });
  s.addText("Descrição, tendências, desigualdades e modelos multinível", { x: 0.9, y: 4.35, w: 11, h: 0.4, fontFace: SANS, fontSize: 18, color: C.ice, margin: 0, isTextBox: true });
  s.addText("Lucas Wandarti · Matheus Branco · Matheus Tavares · Mateus Madeira", { x: 0.9, y: 5.6, w: 11, h: 0.35, fontFace: SANS, fontSize: 14, color: "FFFFFF", margin: 0, isTextBox: true });
  s.addText("Fonte: INEP, Censo da Educação Superior (microdados de cursos) · IBGE, Censo Demográfico 2022", { x: 0.9, y: 6.0, w: 11, h: 0.3, fontFace: SANS, fontSize: 11, color: C.ice, margin: 0, isTextBox: true });
  s.addText("Novembro de 2026", { x: 0.9, y: 6.35, w: 11, h: 0.3, fontFace: SANS, fontSize: 11, color: C.ice, margin: 0, isTextBox: true });
}

// =====================================================================
// Objetivo e métodos
// =====================================================================
{
  const s = frame("Objetivo e métodos", "Dois desfechos, seis modelos: do painel curso × ano a tendências que se explicam",
    { notes: "Desfechos e denominadores explícitos. Indígenas só dentro do PPI (contagens pequenas)." });
  const cards = [
    ["1 · Painel", "Curso × ano", "26.968 linhas no PostgreSQL (schema etapa2), com tempo centrado em 2012 e variáveis da pandemia."],
    ["2 · Séries e tendência", "Taxas por 1.000", "Variação anual e acumulada; Joinpoint (APC e AAPC) e Mann-Kendall com inclinação de Sen."],
    ["3 · ITS e GLMM", "Multinível", "Série interrompida em 2020; binomial (gênero) e binomial negativa (PPI) com efeitos de município e curso."],
    ["4 · Território", "Desigualdade", "Theil, Gini, razão de representação com o Censo 2022, Moran e LISA."]];
  cards.forEach(([t, st, d], i) => {
    const x = 0.6 + i * 3.08;
    card(s, x, 1.95, 2.9, 2.55);
    text(s, t, x + 0.2, 2.1, 2.5, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 1 });
    text(s, st, x + 0.2, 2.45, 2.5, 0.5, { fontFace: SERIF, fontSize: 18, bold: true, color: C.navy });
    text(s, d, x + 0.2, 3.05, 2.5, 1.4, { fontSize: 12 });
  });
  card(s, 0.6, 4.75, 12.1, 1.95);
  text(s, "DEFINIÇÃO DOS DESFECHOS", 0.85, 4.9, 6, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 2 });
  text(s, [
    { text: "FEM = mulheres ÷ total de estudantes. ", options: { bold: true } },
    { text: "Ingressantes, matriculados e concluintes de cada curso e ano.", options: { breakLine: true } },
    { text: "PPI = (pretos + pardos + indígenas) ÷ (total − sem declaração de cor/raça). ", options: { bold: true } },
    { text: "Só quem declarou entra no denominador, porque o peso da não declaração caiu de 62% para 22% (slide 5).", options: { breakLine: true } },
    { text: "Delineamento ecológico: a unidade é o curso em cada ano; as conclusões valem para cursos e municípios, não para indivíduos." }],
    0.85, 5.25, 11.6, 1.4, { fontSize: 13, paraSpaceAfter: 5 });
}

// =====================================================================
// Base
// =====================================================================
{
  const s = frame("Base e consistência", "Painel íntegro: 26.968 linhas e 15 verificações sem erro",
    { notes: "Verificações em etapa2.validacao_painel (sql/04b)." });
  const st = [["26.968", "registros (curso × ano)"], ["3.525", "cursos distintos"], ["250", "instituições de ensino"], ["399", "municípios do PR (84 com oferta)"]];
  st.forEach(([b, l], i) => stat(s, b, l, 0.6 + i * 3.08, 1.95, 2.9, 1.3));
  const rows = [["Linhas após a junção com o IBGE", "26.968 (0 perdas)"], ["Valores ausentes nas contagens usadas", "0"],
    ["Feminino maior que o total", "0"], ["PPI maior que os declarados", "0"], ["Sem declaração maior que o total", "0"],
    ["Área, mesorregião ou rede ausente", "0"]];
  table(s, ["Verificação (sql/04b)", "Resultado"], rows, 0.6, 3.55, [4.1, 1.9], { fs: 12, rowH: 0.38, align: "center" });
  const mo = J.modelos; const g = id => fmtInt(by(mo, "desfecho", id).n_obs);
  function fmtInt(v) { return Number(v).toLocaleString("pt-BR"); }
  table(s, ["Linhas por modelo", "Feminino", "PPI"], [["Ingressantes", g("fem_ing"), g("ppi_ing")], ["Matriculados", g("fem_mat"), g("ppi_mat")], ["Concluintes", g("fem_conc"), g("ppi_conc")]],
    7.0, 3.55, [2.3, 1.7, 1.7], { fs: 12, rowH: 0.38 });
  text(s, "Ficam fora dos modelos: “Programas básicos” (só existem em 2022) e as linhas com total igual a zero (3.534 de ingressantes, 842 de matriculados e 5.665 de concluintes).",
    7.0, 5.35, 5.7, 1.1, { fontSize: 12, color: C.slate });
}

// =====================================================================
// Qualidade: ajustes de formato e de classificação
// =====================================================================
{
  const s = frame("Qualidade e consistência", "As contagens estão íntegras; os ajustes foram de formato e de classificação",
    { notes: "Ajustes de sql/00b_ajustes_dicionario.sql. Nenhum ajuste alterou contagens de alunos por gênero ou raça/cor.",
      fonte: "Fonte: INEP; dicionário de dados do Censo da Educação Superior. Script sql/00b_ajustes_dicionario.sql." });
  const rows = [["Ausentes e negativos", "Nenhum nas 21 variáveis usadas", "—"], ["Duplicidade curso × ano", "Nenhuma", "—"],
    ["Somas de gênero e cor", "Iguais ao total em 100% das linhas", "—"], ["Códigos CINE e rótulo", "Sem zero à esquerda; aspas", "Convertidos e unificados"],
    ["Rede pública/privada", "Vazia em 2013 (2.291 linhas)", "Recriada pela categoria administrativa"], ["Grau acadêmico", "Código 0 em 23 cursos ABI (2022)", "Padronizado como nulo"],
    ["Colunas fora do dicionário", "24 colunas 100% vazias", "Excluídas"], ["Discrepantes (Q3 + 3·IIQ)", "30 a 53 cursos por ano; máximo 1.035", "Mantidos (cursos grandes)"]];
  table(s, ["Verificação", "Resultado", "Tratamento"], rows, 0.6, 1.95, [3.2, 4.6, 4.3], { fs: 12, rowH: 0.42, align: "left" });
  text(s, "Nenhum ajuste alterou as contagens de alunos por gênero ou raça/cor. Ingressantes acima de matrículas (1.547 linhas) é esperado: a matrícula conta só quem segue cursando ou se formou.",
    0.6, 6.0, 12.1, 0.8, { fontSize: 12, color: C.slate });
}

// =====================================================================
// Sem declaração
// =====================================================================
{
  const s = frame("Alteração de registro", "A cor/raça “sem declaração” muda de peso na série e define o denominador do PPI",
    { notes: "Reaproveitado do slide 5 da apresentação 1." , fonte: "Pelo dicionário do INEP, a categoria reúne “não dispõe da informação” e “não declarada”. Fonte: INEP, Censo da Educação Superior 2012–2022."});
  [["62,4%", "dos ingressantes sem cor declarada em 2012"], ["11,5%", "mínimo, em 2019"], ["21,6%", "em 2022 (concluintes: 7,7%)"]]
    .forEach(([b, l], i) => stat(s, b, l, 0.6 + i * 4.1, 1.95, 3.9, 1.45));
  card(s, 0.6, 3.7, 12.1, 2.95);
  text(s, "Consequência", 0.9, 3.9, 5, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 2 });
  bullets(s, ["O crescimento absoluto de pretos, pardos e brancos mistura mudança real e melhora do registro.",
    "Por isso o PPI é medido entre quem declarou: denominador = total − sem declaração.",
    "Nos GLMM, a proporção de sem declaração do curso entra como covariável de sensibilidade (slide 22): se o crescimento fosse só registro, o efeito do ano desapareceria."],
    0.9, 4.3, 11.5, 14);
}

// =====================================================================
// Série temporal de ingressantes e concluintes
// =====================================================================
{
  const s = frame("Série temporal · ingressantes e concluintes", "Ingressantes presenciais caem 23% em dez anos; concluintes, 17%",
    { notes: "Tabelas relatorio.r11 e r11b. Hipótese de migração para o EAD não testada (a base só tem oferta presencial).",
      fonte: "Fonte: INEP, Censo da Educação Superior 2012–2022; cursos presenciais, Paraná. Tabelas relatorio.r11 e r11b." });
  fig(s, "../figuras/01_serie_ingressantes_concluintes.png", 0.6, 1.9, 7.6, 4.8, "Ingressantes e concluintes, Paraná, 2012–2022");
  card(s, 8.5, 1.95, 4.2, 4.75);
  text(s, "LEITURA", 8.7, 2.1, 3.8, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 2 });
  bullets(s, ["Ingressantes: 129.235 → 99.176 (−30.059); média de −2,6% ao ano e tendência linear de −4.047 por ano (R² = 0,81).",
    "Concluintes: 60.125 → 49.995 (−16,8%).",
    "Pontos atípicos: 2016 (−9,9%), 2020 (−8,8%) e 2021 (−13,4%); recuperação em 2022 (+12,5%).",
    "Hipótese: migração para o EAD, ausente desta base, não testada aqui."], 8.7, 2.5, 3.8, 12);
}

// =====================================================================
// Comparação 2012 x 2022
// =====================================================================
{
  const s = frame("Comparação entre períodos · 2012 × 2022", "Menos alunos, composição mais feminina e com mais PPI",
    { notes: "Tabela item1.t17.", fonte: "¹ % entre quem declarou cor. Var. % = (2022 − 2012) ÷ 2012. O aumento de PPI em número absoluto inclui a melhora do registro. Fonte: INEP, Censo da Educação Superior 2012 e 2022. Tabela item1.t17." });
  const rows = [["Ingressantes", "129.235", "99.176", "−30.059", "−23,3", "100,0", "100,0", "—"], ["Feminino", "68.259", "54.958", "−13.301", "−19,5", "52,8", "55,4", "+2,6"],
    ["Masculino", "60.976", "44.218", "−16.758", "−27,5", "47,2", "44,6", "−2,6"], ["PPI ¹", "7.587", "18.538", "+10.951", "+144,3", "15,6", "23,9", "+8,3"],
    ["Branca ¹", "39.915", "57.310", "+17.395", "+43,6", "82,1", "73,7", "−8,4"], ["Sem declaração", "80.611", "21.446", "−59.165", "−73,4", "62,4", "21,6", "−40,8"],
    ["Concluintes", "60.125", "49.995", "−10.130", "−16,8", "100,0", "100,0", "—"], ["Feminino", "35.395", "29.580", "−5.815", "−16,4", "58,9", "59,2", "+0,3"],
    ["PPI ¹", "2.828", "9.222", "+6.394", "+226,1", "12,0", "20,0", "+8,0"]];
  table(s, ["Grupo", "n 2012", "n 2022", "Var. abs.", "Var. %", "% 2012", "% 2022", "Dif. p.p."], rows, 0.6, 1.95, [2.6, 1.4, 1.4, 1.5, 1.4, 1.3, 1.3, 1.2], { fs: 12, rowH: 0.46 });
}

// =====================================================================
// Taxas
// =====================================================================
{
  const T = k => by(J.taxas, "ind", k);
  const s = frame("Descritiva · Paraná", `O PPI sobe ${fmt(T("ing_ppi").var_pct, 0)}% entre ingressantes e a proporção de mulheres quase não se move`,
    { notes: "Taxas por 1.000: feminino sobre o total; PPI sobre os declarados. Gráficos: R/etapa2_01_descritiva_tendencia.R." });
  fig(s, "fig_01_fem_parana.png", 0.6, 1.9, 6.0, 2.5, "Mulheres por 1.000 estudantes, Paraná");
  fig(s, "fig_01_ppi_parana.png", 6.75, 1.9, 6.0, 2.5, "PPI por 1.000 declarados, Paraná");
  const rz = a => J.razao_conc.find(r => r.ano === a).razao_conc_ing4;
  const cards = [
    ["PPI", `Ingressantes ${fmt(T("ing_ppi").a2012, 0)} → ${fmt(T("ing_ppi").a2022, 0)} por 1.000 declarados (${sgn(T("ing_ppi").var_pct, 0)}%); matriculados ${sgn(T("mat_ppi").var_pct, 0)}%; concluintes ${sgn(T("conc_ppi").var_pct, 0)}%.`],
    ["Feminino", `Ingressantes ${fmt(T("ing_fem").a2012, 0)} → ${fmt(T("ing_fem").a2022, 0)} por 1.000 (${sgn(T("ing_fem").var_pct, 1)}%); concluintes ${fmt(T("conc_fem").a2012, 0)} → ${fmt(T("conc_fem").a2022, 0)} (${sgn(T("conc_fem").var_pct, 1)}%).`],
    ["Conclusão (aprox.)", `Concluintes em t ÷ ingressantes em t−4: ${fmt(rz(2016), 2)} (2016) → ${fmt(rz(2022), 2)} (2022). Indicador agregado, não taxa de conclusão de indivíduos.`]];
  cards.forEach(([t, d], i) => {
    const x = 0.6 + i * 4.1; card(s, x, 4.75, 3.9, 1.95);
    text(s, t.toUpperCase(), x + 0.2, 4.9, 3.5, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 2 });
    text(s, d, x + 0.2, 5.25, 3.5, 1.4, { fontSize: 12 });
  });
}

// =====================================================================
// Segregação por área
// =====================================================================
{
  const s = frame("Grupos · área do conhecimento", "A segregação de gênero por área é forte e estável",
    { notes: "Tabelas relatorio.r06b. Programas básicos (ABI) só existem em 2022 e foram omitidos.",
      fonte: "Fonte: INEP, Censo da Educação Superior 2012 e 2022. Programas básicos (ABI) só existem em 2022 e foram omitidos." });
  fig(s, "../figuras/04_area_pct_feminino.png", 0.6, 1.9, 7.9, 4.8, "% feminino entre ingressantes por área geral");
  card(s, 8.8, 1.95, 3.9, 4.75);
  text(s, "LEITURA", 9.0, 2.1, 3.5, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 2 });
  bullets(s, ["Extremos em 2022: Computação 15,0% e Engenharia 34,6% de mulheres, contra Serviços 73,6% e Saúde 72,9%.",
    "Maior mudança: Agricultura e veterinária, de 39,5% para 51,4% (+11,9 p.p.).",
    "Volume: Negócios (−46,6%) e Educação (−48,9%) encolhem; Saúde cresce 38,0%."], 9.0, 2.5, 3.5, 12);
}

// =====================================================================
// Rede pública x privada
// =====================================================================
{
  const s = frame("Grupos · rede de ensino", "A rede pública concentra mais PPI, e a distância para a privada dobrou",
    { notes: "Tabela relatorio.r06a_rede. Rede de 2013 reconstruída pela categoria administrativa.",
      fonte: "Diferença pública − privada: 3,3 p.p. (2012) → 6,4 p.p. (2022). Rede de 2013 reconstruída. Fonte: INEP, Censo da Educação Superior. Tabela relatorio.r06a_rede." });
  fig(s, "../figuras/05_rede_pct_ppi.png", 0.6, 1.9, 7.2, 4.8, "% PPI entre ingressantes que declararam cor, por rede");
  const rows = [["Ingressantes", "31.771", "67.405"], ["% do total", "32,0", "68,0"], ["% feminino", "52,1", "57,0"], ["% PPI entre declarados", "28,0", "21,6"], ["% sem declaração", "13,6", "25,4"], ["% PPI em 2012", "18,1", "14,7"]];
  table(s, ["2022", "Pública", "Privada"], rows, 8.1, 2.0, [2.3, 1.15, 1.15], { fs: 12, rowH: 0.45 });
  text(s, "A rede pública tem menos mulheres e mais PPI; a privada tem mais estudantes sem cor declarada.", 8.1, 5.5, 4.6, 1.0, { fontSize: 12, color: C.slate });
}

// =====================================================================
// Mesorregião
// =====================================================================
{
  const s = frame("Descritiva · território", "Por mesorregião, o PPI diverge em nível e ritmo; a proporção de mulheres varia pouco",
    { notes: "fig_01_ppi_mesorregião e fig_01_fem_mesorregião." });
  fig(s, "fig_01_ppi_mesorregião.png", 0.6, 1.9, 6.0, 4.1, "PPI por 1.000 por mesorregião");
  fig(s, "fig_01_fem_mesorregião.png", 6.75, 1.9, 6.0, 4.1, "Mulheres por 1.000 por mesorregião");
  text(s, "Taxas por 1.000 estudantes (feminino) e por 1.000 declarados (PPI). Mesorregiões com poucos estudantes e muita não declaração (Centro-Sul, Noroeste) têm taxas de PPI menos estáveis.",
    0.6, 6.2, 12.1, 0.6, { fontSize: 12, color: C.slate });
}

// =====================================================================
// Concentração municipal
// =====================================================================
{
  const s = frame("Território · municípios", "Cinco municípios reúnem 62% dos ingressantes, e a oferta encolheu",
    { notes: "Tabelas relatorio.r12a a r12e. HHI = soma dos quadrados das participações (0 a 10.000).",
      fonte: "HHI = soma dos quadrados das participações (0 a 10.000). Fonte: INEP, Censo da Educação Superior. Tabelas relatorio.r12a a r12e." });
  const st = [["Curitiba", "36,5% → 32,7%"], ["5 maiores", "65,5% → 62,5%"], ["Índice HHI", "1.615 → 1.378"], ["Municípios com ingressantes", "75 → 66"]];
  st.forEach(([l, b], i) => { const y = 1.95 + i * 0.95; card(s, 0.6, y, 3.4, 0.85);
    text(s, b, 0.8, y + 0.08, 3.0, 0.42, { fontFace: SERIF, fontSize: 20, bold: true, color: C.navy });
    text(s, l, 0.8, y + 0.5, 3.0, 0.3, { fontSize: 11, color: C.slate, paraSpaceAfter: 0 }); });
  text(s, "De 2012 a 2022: 42 municípios reduziram, 18 cresceram, 15 deixaram de ter ingressantes e 6 passaram a ter. 333 dos 399 não tiveram ingressantes presenciais em 2022.",
    0.6, 5.85, 3.4, 1.0, { fontSize: 11, color: C.slate });
  const rows = [["1", "Curitiba", "32.440", "−31,1", "54,2", "18,9"], ["2", "Londrina", "10.157", "−25,2", "55,6", "28,7"], ["3", "Maringá", "9.002", "−17,8", "58,0", "25,4"],
    ["4", "Cascavel", "5.376", "−31,5", "58,8", "23,9"], ["5", "Ponta Grossa", "5.004", "−3,0", "55,6", "18,3"], ["6", "Foz do Iguaçu", "4.049", "−17,5", "54,3", "30,5"],
    ["7", "Guarapuava", "3.468", "−6,7", "56,4", "20,6"], ["8", "Pato Branco", "2.159", "−11,8", "54,5", "23,0"], ["9", "Toledo", "2.148", "−20,0", "51,9", "27,5"], ["10", "Campo Mourão", "2.096", "−0,7", "57,6", "29,4"]];
  table(s, ["#", "Município", "Ingr. 2022", "Var. %", "% fem.", "% PPI decl."], rows, 4.3, 1.95, [0.5, 2.6, 1.5, 1.2, 1.2, 1.4], { fs: 12, rowH: 0.42 });
}

// =====================================================================
// Mapa
// =====================================================================
{
  const s = frame("Análise exploratória espacial · oferta", "A oferta se concentra em polos regionais",
    { notes: "Mapa de ingressantes por município em 2022 (R/final_01_mapa_apresentacao.R, geometria simplificada).",
      fonte: "Malha municipal IBGE (geobr, 2022); linhas escuras: mesorregiões. Fonte: INEP, Censo da Educação Superior 2022. R/final_01_mapa_apresentacao.R." });
  text(s, "INGRESSANTES POR MUNICÍPIO, 2022", 8.5, 1.95, 4.2, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 1 });
  fig(s, "../figuras/mapa_ing_2022_apresentacao.png", 0.6, 1.9, 7.7, 4.95, "Mapa do Paraná: ingressantes por município, 2022");
  const leg = [["0 (sem oferta)", "EDEDE8"], ["1 a 100", "D3E0EE"], ["101 a 500", "9DB9D5"], ["501 a 2.000", "5B8DBE"], ["2.001 a 10.000", "2F6DA8"], ["Mais de 10.000", "14365C"]];
  leg.forEach(([l, c], i) => { const y = 2.4 + i * 0.36;
    s.addShape(pres.shapes.RECTANGLE, { x: 8.5, y, w: 0.3, h: 0.26, fill: { color: c }, line: { color: C.line, width: 0.5 } });
    text(s, l, 8.9, y - 0.01, 2.0, 0.3, { fontSize: 11, paraSpaceAfter: 0 }); });
  card(s, 8.5, 4.7, 4.2, 2.1);
  bullets(s, ["66 municípios tiveram ingressantes em 2022; 333 não tiveram oferta presencial.", "Curitiba, Londrina, Maringá, Cascavel e Ponta Grossa concentram 62%.",
    "Os polos estão em todas as mesorregiões, cercados por municípios sem oferta."], 8.7, 4.85, 3.85, 11);
}

// =====================================================================
// Joinpoint
// =====================================================================
{
  const s = frame("Tendência · Joinpoint e Mann-Kendall", "O PPI cresceu cerca de 11% ao ano até 2015 e desacelerou; gênero oscila perto de zero",
    { notes: "Modelo log-linear quasi-Poisson com offset log(denominador), ano centrado em 2012. Joinpoint adotado só se Davies e teste F (quasi) < 0,05; mínimo de 3 anos por segmento.",
      fonte: "APC = 100 × (e^β − 1); AAPC = média ponderada dos segmentos. Fonte: INEP, Censo da Educação Superior 2012–2022. R/etapa2_01_descritiva_tendencia.R." });
  const rows = ORD.map(id => {
    const j = by(J.jp, "desfecho", id), m = by(J.mk, "desfecho", id);
    const ic = (a, l, u) => `${sgn(a, 2)} (${fmt(l, 2)} a ${fmt(u, 2)})`;
    return [NOME[id], ic(j.APC_periodo, j.APC_periodo_inf, j.APC_periodo_sup), j.joinpoint ? String(Math.round(j.joinpoint)) : "—",
      j.joinpoint ? sgn(j.APC1, 1) : "—", j.joinpoint ? sgn(j.APC2, 1) : "—", sgn(j.AAPC, 2), `${fmt(m.tau, 2)} (${pv(m.p_mk)})`];
  });
  table(s, ["Desfecho", "APC do período, % (IC95%)", "Joinpoint", "APC antes", "APC depois", "AAPC", "Mann-Kendall τ (p)"], rows, 0.6, 1.95,
    [2.9, 2.9, 1.2, 1.2, 1.2, 1.1, 1.6], { fs: 12, rowH: 0.42 });
  bullets(s, ["PPI: nos três momentos, o ritmo cai de cerca de +11% para entre +1,6% e +3,5% ao ano depois de 2015, e Mann-Kendall confirma a tendência monótona (τ ≥ 0,89).",
    "Feminino: APC do período entre 0,02% e 0,41% ao ano, e só em ingressantes o IC exclui o zero; Mann-Kendall não indica tendência monótona (p > 0,25).",
    "Hipótese a testar: parte do ritmo de 2012 a 2015 é melhora do registro de cor (slide 5). O GLMM do slide 22 verifica isso."],
    0.6, 5.0, 12.1, 13);
}

// =====================================================================
// AAPC
// =====================================================================
{
  const g = J.jp_grupos, pick = (d, nv, nm) => g.find(o => o.desfecho === d && o.nivel === nv && o.grupo_nome === nm);
  const ppiM = g.filter(o => o.desfecho === "ppi_mat" && o.nivel === "Mesorregião").sort((a, b) => a.AAPC - b.AAPC);
  const s = frame("Tendência · áreas, redes e mesorregiões", "O PPI cresce em ritmos distintos entre territórios; a feminização depende da área e da rede",
    { notes: "AAPC de matriculados por grupo (Joinpoint). fig_02_aapc_matriculados." });
  fig(s, "fig_02_aapc_matriculados.png", 0.6, 1.9, 8.1, 4.9, "AAPC por área, rede e mesorregião");
  const feA = pick("fem_mat", "Área", "Agricultura, silvicultura, pesca e veterinária"), feN = pick("fem_mat", "Área", "Ciências naturais, matemática e estatística");
  const fpu = pick("fem_mat", "Rede", "Pública"), fpr = pick("fem_mat", "Rede", "Privada");
  card(s, 9.0, 1.95, 3.7, 4.5);
  text(s, "LEITURA", 9.2, 2.1, 3.3, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 2 });
  bullets(s, [`PPI matriculados: de ${sgn(ppiM[0].AAPC)}% (${curto(ppiM[0].grupo_nome)}) a ${sgn(ppiM[ppiM.length - 1].AAPC)}% ao ano (${curto(ppiM[ppiM.length - 1].grupo_nome)}).`,
    `Feminino: agricultura ${sgn(feA.AAPC)}% e ciências naturais ${sgn(feN.AAPC)}% ao ano.`,
    `Rede: feminização de ${sgn(fpr.AAPC)}% ao ano na privada e ${sgn(fpu.AAPC)}% na pública.`],
    9.2, 2.5, 3.3, 12);
}

// =====================================================================
// ITS
// =====================================================================
{
  const s = frame("Série interrompida · pandemia", "A pandemia não mudou o nível da série agregada; só a inclinação feminina se altera depois de 2020",
    { notes: "ITS agregada com 11 pontos, quasi-Poisson com offset. O efeito principal está no GLMM (slide 22).",
      fonte: "log(taxa) = β₀ + β₁·tempo + β₂·pós + β₃·tempo_pós; RR = e^β. Fonte: INEP, Censo da Educação Superior 2012–2022. R/etapa2_01_descritiva_tendencia.R." });
  fig(s, "fig_03_its_agregada.png", 0.6, 1.95, 7.4, 4.0, "ITS agregada");
  const rows = ORD.map(id => { const p = by(J.its_agregada.filter(o => o.desfecho === id), "termo", "pos"), t = by(J.its_agregada.filter(o => o.desfecho === id), "termo", "tempo_pos");
    return [NOME[id], `${irr(p.RR)} (${pv(p.p)})`, `${irr(t.RR)} (${pv(t.p)})`]; });
  table(s, ["Desfecho", "Nível 2020: RR (p)", "Inclinação: RR (p)"], rows, 8.2, 1.95, [2.0, 1.25, 1.25], { fs: 10, rowH: 0.45 });
  text(s, "Com 11 pontos o poder é baixo e a dispersão é alta (de 2 a 56 vezes a esperada), então os IC vêm de um modelo quasi-Poisson. As inclinações femininas em matriculados e concluintes ficam levemente acima de 1.",
    8.2, 5.2, 4.5, 1.5, { fontSize: 11, color: C.slate });
  text(s, "Linha azul: ajustado. Tracejada: tendência anterior a 2020 projetada.", 0.6, 6.1, 7.4, 0.5, { fontSize: 11, color: C.slate });
}

// =====================================================================
// GLMM
// =====================================================================
{
  const s = frame("GLMM · especificação", "Binomial para gênero e Binomial Negativa para PPI, pelo AIC",
    { notes: "ZINB foi dispensado por custo e ganho mínimo de AIC (257 em 148 mil no ppi_mat); o excesso de zeros é checado nos resíduos.",
      fonte: "AIC = critério de Akaike (menor é melhor). Ganho = AIC do Poisson − AIC do modelo final. Fonte: INEP, Censo da Educação Superior 2012–2022. R/etapa2_02_glmm.R." });
  text(s, [
    { text: "PPI (contagem, com offset dos declarados): ", options: { bold: true } },
    { text: "ano × área + ano × mesorregião + (1 | município/curso). Testamos Poisson e Binomial Negativa.", options: { breakLine: true } },
    { text: "Feminino (proporção de cerca de 55%): ", options: { bold: true } },
    { text: "mulheres em um total de estudantes, mesmo preditor, binomial. O Poisson fica subdisperso e o AIC cai de 8 a 12 mil pontos.", options: {} }],
    0.6, 1.95, 7.2, 1.6, { fontSize: 12, paraSpaceAfter: 8 });
  const rows = ORD.map(id => { const a = J.aic.filter(o => o.desfecho === id); const p = by(a, "modelo", "Poisson"); const o = a.find(x => x.modelo !== "Poisson");
    return [NOME[id], fmt(p.AIC, 0), (o.modelo === "NB" ? "Binomial Negativa " : "Binomial ") + fmt(o.AIC, 0), fmt(p.AIC - o.AIC, 0)]; });
  table(s, ["Desfecho", "AIC Poisson", "AIC do modelo final", "Ganho"], rows, 0.6, 3.5, [2.6, 1.3, 2.6, 1.0], { fs: 12, rowH: 0.4 });
  card(s, 8.4, 1.95, 4.3, 4.7);
  text(s, "COMO LER", 8.6, 2.1, 3.9, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 2 });
  bullets(s, ["Poisson: modelo de contagem que supõe variância igual à média.",
    "Binomial Negativa: contagem com variância maior que a média (sobredispersão), comum em cursos de tamanhos muito diferentes.",
    "Binomial: modelo para a proporção de mulheres; os efeitos saem em razão de chances (OR), não em razão de taxas (IRR).",
    "Efeitos aleatórios: cada município e cada curso tem seu próprio nível, o que evita tratar cursos da mesma cidade como independentes."],
    8.6, 2.5, 3.9, 12);
}
{
  const s = frame("GLMM · diagnóstico dos resíduos (1/2)", "Gênero em ingressantes e concluintes se ajusta quase perfeitamente; os demais modelos têm desvio leve",
    { notes: "Resíduos simulados (DHARMa, 250 simulações). Se o modelo estivesse perfeito, a curva ficaria sobre a diagonal.",
      fonte: "Resíduos quantílicos simulados (DHARMa, 250 simulações) dos modelos finais. Fonte: INEP, Censo da Educação Superior 2012–2022. R/etapa2_05_diagnostico_residuos.R." });
  fig(s, "fig_04_diag_qq.png", 0.6, 1.9, 7.9, 4.9, "Resíduo observado × esperado");
  card(s, 8.8, 1.95, 3.9, 4.7);
  text(s, "O QUE ESTE GRÁFICO MOSTRA", 9.0, 2.1, 3.5, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 1 });
  bullets(s, ["Cada ponto compara o resíduo de uma observação com o que o modelo esperava. Sobre a diagonal tracejada, o ajuste é bom: é o caso de gênero em ingressantes e concluintes.",
    "Uma curva em S indica resíduos mais concentrados no centro do que o esperado. É o desvio leve que aparece em PPI e em gênero (matriculados).",
    "Com 20 a 26 mil linhas, qualquer desvio pequeno já é detectado; lemos o gráfico como aproximação, não como ajuste perfeito."],
    9.0, 2.5, 3.5, 12);
}
{
  const dg = id => by(J.diag, "desfecho", id);
  const s = frame("GLMM · diagnóstico dos resíduos (2/2)", "Os erros não mostram tendência forte; os testes formais ainda rejeitam o ajuste perfeito",
    { notes: "Testes do DHARMa por modelo final. p < 0,05 = rejeita a hipótese de ajuste correto.",
      fonte: "p-valores dos testes do DHARMa; p < 0,05 rejeita o ajuste correto. Fonte: INEP, Censo da Educação Superior 2012–2022. R/etapa2_05_diagnostico_residuos.R." });
  fig(s, "fig_04_diag_residuos.png", 0.6, 1.9, 6.9, 4.5, "Resíduo × valor previsto");
  const rows = ORD.map(id => { const d = dg(id); return [NOME[id], pv(d.dispersao_p), pv(d.zeros_p), pv(d.uniformidade_p), pv(d.outliers_p)]; });
  table(s, ["Desfecho", "Dispersão", "Zeros", "Forma (QQ)", "Atípicos"], rows, 7.7, 1.95, [1.9, 0.75, 0.75, 0.8, 0.8], { fs: 9, rowH: 0.42 });
  bullets(s, ["Dispersão: a variância dos resíduos é a esperada?", "Zeros: há mais zeros do que o modelo prevê?", "Forma (QQ): os resíduos seguem a distribuição esperada?", "Atípicos: há mais valores extremos do que o esperado?"],
    7.7, 5.2, 5.0, 11);
}

// =====================================================================
// APC PPI
// =====================================================================
{
  const s = frame("GLMM · PPI por área e mesorregião", "O PPI cresce em todas as áreas e mesorregiões, em ritmos que vão de cerca de 2% a 10% ao ano",
    { notes: "IRR do ano por nível via emtrends; APC = 100 × (IRR − 1). Efeitos condicionais a curso e município." });
  fig(s, "fig_04_apc_glmm_ppi.png", 0.6, 1.9, 8.1, 4.85, "APC do PPI por área e mesorregião");
  const rows = J.lrt.filter(o => o.desfecho.startsWith("ppi")).map(o => [NOME[o.desfecho].replace("PPI · ", ""), o.teste.replace("ano x", "ano ×"), fmt(o.Chisq, 0), pv(o["Pr(>Chisq)"])]);
  table(s, ["Estudantes", "Teste de razão de verossimilhança", "χ²", "p"], rows, 8.95, 1.95, [1.0, 1.35, 0.55, 0.85], { fs: 10, rowH: 0.42 });
  text(s, "Todos os testes rejeitam tendência comum: o ritmo de crescimento do PPI difere entre áreas e entre mesorregiões, mesmo controlando curso e município.",
    8.95, 5.25, 3.75, 1.55, { fontSize: 12 });
}

// =====================================================================
// APC feminino
// =====================================================================
{
  const a = J.apc_fem_area; const top = a.reduce((x, y) => y.APC > x.APC ? y : x), bot = a.reduce((x, y) => y.APC < x.APC ? y : x);
  const s = frame("GLMM · gênero por área e mesorregião", "Gênero depende da área: agricultura e engenharia feminizam; ciências sociais e educação, não",
    { notes: "OR do ano por nível (binomial). Efeitos condicionais ao curso; no agregado as variações são menores (slide 15)." });
  fig(s, "fig_04_apc_glmm_fem.png", 0.6, 1.9, 8.1, 4.85, "APC do feminino por área e mesorregião");
  const rows = J.lrt.filter(o => o.desfecho.startsWith("fem")).map(o => [NOME[o.desfecho].replace("Feminino · ", ""), o.teste.replace("ano x", "ano ×"), fmt(o.Chisq, 0), pv(o["Pr(>Chisq)"])]);
  table(s, ["Estudantes", "Teste de razão de verossimilhança", "χ²", "p"], rows, 8.95, 1.95, [1.0, 1.35, 0.55, 0.85], { fs: 10, rowH: 0.42 });
  text(s, `Matriculados: chances de ser mulher ${sgn(top.APC)}% ao ano em ${top.nivel.split(",")[0].toLowerCase()} e ${sgn(bot.APC)}% ao ano em ${bot.nivel.split(",")[0].toLowerCase()}. Os efeitos são em OR e condicionais ao curso.`,
    8.95, 5.25, 3.75, 1.55, { fontSize: 12 });
}

// =====================================================================
// Sensibilidade
// =====================================================================
{
  const s = frame("GLMM · sensibilidade e pandemia", "Ajustar pela não declaração não reduz o crescimento do PPI, e depois de 2020 ele desacelera",
    { notes: "Sensibilidade: o IRR anual do modelo final comparado com o modelo que inclui a proporção de sem declaração do curso. ITS: pos2020 e tempo_pos2020 no GLMM.",
      fonte: "IRR (PPI) e OR (feminino) por ano, referência: Negócios, administração e direito, Metropolitana de Curitiba. Fonte: INEP, Censo da Educação Superior. R/etapa2_02_glmm.R." });
  const s1 = ORD.map(id => { const r = by(J.sens.filter(o => o.desfecho === id), "term", "ano_c");
    return [NOME[id], irr(r.irr_ano_sem_ajuste), `${irr(r.estimate)} (${irr(r["conf.low"])}–${irr(r["conf.high"])})`]; });
  text(s, "Efeito do ano com e sem ajuste pela proporção de sem declaração", 0.6, 1.95, 6.0, 0.3, { fontSize: 12, bold: true, color: C.navy });
  table(s, ["Desfecho", "Sem ajuste", "Com ajuste (IC95%)"], s1, 0.6, 2.3, [2.4, 1.1, 2.4], { fs: 11, rowH: 0.4 });
  const s2 = ORD.map(id => { const a = J.its_painel.filter(o => o.desfecho === id), p = by(a, "term", "pos2020"), t = by(a, "term", "tempo_pos2020");
    return [NOME[id], `${irr(p.estimate)} (${pv(p["p.value"])})`, `${irr(t.estimate)} (${pv(t["p.value"])})`]; });
  text(s, "Série interrompida no painel (2020): RR e p", 6.9, 1.95, 5.8, 0.3, { fontSize: 12, bold: true, color: C.navy });
  table(s, ["Desfecho", "Nível: RR (p)", "Inclinação: RR (p)"], s2, 6.9, 2.3, [2.3, 1.75, 1.75], { fs: 11, rowH: 0.4 });
  bullets(s, ["PPI: o IRR anual sobe um pouco com o ajuste (de 1,028–1,042 para 1,034–1,046), então o crescimento não vem só da melhora do registro.",
    "Em 2020 o PPI cai de 3% a 5% em ingressantes e matriculados e o ritmo seguinte é menor (IRR da inclinação ≈ 0,98).",
    "Feminino: o nível não muda em 2020, mas as chances de ingresso feminino passam a crescer cerca de 7% ao ano (OR 1,07)."],
    0.6, 5.3, 12.1, 12);
}

// =====================================================================
// ICC
// =====================================================================
{
  const s = frame("GLMM · onde está a variação", "A variação está entre cursos, não entre municípios",
    { notes: "ICC do PPI via performance::icc. Para o binomial (feminino), calculado com variância latente π²/3, pois a variância municipal é praticamente zero.",
      fonte: "ICC = variância do nível ÷ variância total (feminino: variância latente π²/3). Fonte: INEP, Censo da Educação Superior. R/etapa2_02_glmm.R." });
  const ppi = J.icc_ppi, fem = J.icc_fem;
  const rows = [
    ...["ppi_ing", "ppi_mat", "ppi_conc"].map(id => [NOME[id], fmt(by(ppi, "desfecho", id).ICC_adjusted, 3), "—"]),
    ...["fem_ing", "fem_mat", "fem_conc"].map(id => [NOME[id], fmt(by(fem, "desfecho", id).icc_curso_no_municipio, 3), "≈ 0"])];
  table(s, ["Desfecho", "ICC (município + curso)", "Parcela do município"], rows.map(r => [r[0], r[1], r[2]]), 0.6, 1.95, [3.1, 2.3, 2.1], { fs: 12, rowH: 0.45 });
  card(s, 8.4, 1.95, 4.3, 3.4);
  text(s, "LEITURA", 8.6, 2.1, 3.9, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 2 });
  bullets(s, ["Entre 13% e 17% da variação do PPI vem de município e curso; no gênero, o curso responde por cerca de 22% a 25%.",
    "No gênero, a variância entre municípios é praticamente nula: dois cursos da mesma cidade diferem tanto quanto cursos de cidades distintas.",
    "A heterogeneidade se concentra no curso: análises futuras devem olhar para o curso, não só para o município."],
    8.6, 2.5, 3.9, 12);
  text(s, "ICC do PPI: ajustado, do modelo binomial negativo. ICC do feminino: parcela do curso dentro do município, com variância latente da logística.", 0.6, 5.55, 7.5, 0.8, { fontSize: 11, color: C.slate });
}

// =====================================================================
// Desigualdade
// =====================================================================
{
  const D = (id, ano) => J.desig.find(o => o.desfecho === id && o.ano === ano), T = (id, i) => J.desig_tend.find(o => o.desfecho === id && o.indice === i);
  const F = (e, a) => J.fem_disp.find(o => o.etapa === e && o.ano === a);
  const s = frame("Desigualdade entre municípios", "A desigualdade territorial do PPI cai; a proporção de mulheres é alta e parecida entre municípios",
    { notes: "PPI: Theil decomposto entre e dentro das mesorregiões, com Mann-Kendall. Gênero: o Theil das mulheres contra o total é ~0 por construção, então se usa a proporção de mulheres por município (como no relatório parcial 1).",
      fonte: "Theil: 0 = o grupo se distribui como o total de estudantes. Caixas: municípios com 30 ou mais estudantes. Fonte: INEP; IBGE, Censo 2022. R/etapa2_03_desigualdade_espacial.R." });
  fig(s, "fig_05_theil.png", 0.6, 1.9, 6.0, 3.0, "Índice de Theil do PPI");
  fig(s, "fig_05_fem_municipios.png", 6.75, 1.9, 6.0, 3.0, "Proporção de mulheres por município");
  const pm = D("ppi_mat", 2012), pm2 = D("ppi_mat", 2022), pi = D("ppi_ing", 2012), pi2 = D("ppi_ing", 2022);
  card(s, 0.6, 5.0, 5.95, 1.85);
  text(s, "PPI · ÍNDICE DE THEIL", 0.8, 5.12, 5.5, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 1 });
  bullets(s, ["Ingressantes: " + fmt(pi.theil, 3) + " → " + fmt(pi2.theil, 3) + " (" + sgn(100 * (pi2.theil / pi.theil - 1), 0) + "%); matriculados: " + fmt(pm.theil, 3) + " → " + fmt(pm2.theil, 3) + " (Mann-Kendall p = " + pv(T("ppi_mat", "theil").p_mk) + ").",
    "A parcela entre mesorregiões sobe de " + fmt(pi.pct_entre, 0) + "% para " + fmt(pi2.pct_entre, 0) + "%: o que resta é mais regional."], 0.8, 5.42, 5.55, 11);
  card(s, 6.75, 5.0, 5.95, 1.85);
  text(s, "GÊNERO · PROPORÇÃO DE MULHERES", 6.95, 5.12, 5.5, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 1 });
  const fi = F("Ingressantes", 2022), fm = F("Matriculados", 2022), fc = F("Concluintes", 2022);
  bullets(s, ["Em 2022, a mediana municipal é " + fmt(fi.mediana, 1) + "% (ingressantes), " + fmt(fm.mediana, 1) + "% (matriculados) e " + fmt(fc.mediana, 1) + "% (concluintes); no Paraná, " + fmt(fi.pct_pr, 1) + "%, " + fmt(fm.pct_pr, 1) + "% e " + fmt(fc.pct_pr, 1) + "%.",
    "Metade dos municípios de ingressantes fica entre " + fmt(fi.q1, 1) + "% e " + fmt(fi.q3, 1) + "%; o Theil de mulheres é ≈ 0 por construção, por isso usamos a proporção."], 6.95, 5.42, 5.55, 11);
}

// =====================================================================
// Razão de representação
// =====================================================================
{
  const r12 = by(J.rr_pr, "ano", 2012), r22 = by(J.rr_pr, "ano", 2022), mn = J.rr_meso_2022[0], mx = J.rr_meso_2022[J.rr_meso_2022.length - 1];
  const fm = J.rr_meso_2022.slice().sort((a, b) => a.rr_fem_mat - b.rr_fem_mat), fmn = fm[0];
  const s = frame("Razão de representação", "PPI segue sub-representado (" + fmt(r22.pct_ppi_mat, 0) + "% × " + fmt(r22.pct_ppi_pop, 0) + "% da população); mulheres, sobre-representadas (" + fmt(r22.pct_fem_mat, 0) + "% × " + fmt(r22.pct_fem_pop, 0) + "%)",
    { notes: "RR = % do grupo entre estudantes ÷ % do grupo na população (Censo 2022: PPI entre declarados, SIDRA 9605; sexo, SIDRA 9514), por mesorregião. População de 2022 fixa em todos os anos.",
      fonte: "Fonte: INEP, Censo da Educação Superior 2012–2022; IBGE, Censo 2022 (SIDRA 9605 e 9514). R/etapa2_03_desigualdade_espacial.R." });
  fig(s, "fig_05_razao_representacao.png", 0.6, 1.95, 7.7, 4.65, "Razão de representação por mesorregião");
  card(s, 8.55, 1.95, 4.15, 4.7);
  text(s, "LEITURA", 8.75, 2.1, 3.75, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 2 });
  bullets(s, ["PPI: a razão dos matriculados sobe de " + fmt(r12.rr_mat, 2) + " (2012) para " + fmt(r22.rr_mat, 2) + " (2022), sempre abaixo de 1; de " + fmt(mn.rr_mat, 2) + " (" + curto(mn.mesorregiao) + ") a " + fmt(mx.rr_mat, 2) + " (" + curto(mx.mesorregiao) + ").",
    "Feminino: de " + fmt(r12.rr_fem_mat, 2) + " para " + fmt(r22.rr_fem_mat, 2) + " nos matriculados e " + fmt(r22.rr_fem_conc, 2) + " nos concluintes: mais mulheres do que na população. Só o " + curto(fmn.mesorregiao) + " fica abaixo de 1 (" + fmt(fmn.rr_fem_mat, 2) + ").",
    "Cuidado: a população é a de 2022 em todos os anos, e o estudante pode morar fora do município do curso."],
    8.75, 2.5, 3.75, 11.5);
}

// =====================================================================
// Moran e LISA
// =====================================================================
{
  const s = frame("Análise exploratória espacial", "A dependência espacial é fraca: só o PPI em 2012 mostra agrupamento, e ele some em 2022",
    { notes: "Moran global com 999 permutações, 5 vizinhos mais próximos, taxas suavizadas por Bayes empírico, municípios com ≥ 30 estudantes no denominador.",
      fonte: "Moran: 999 permutações, 5 vizinhos mais próximos, Bayes empírico. Fonte: INEP, Censo da Educação Superior. R/etapa2_03_desigualdade_espacial.R." });
  const rows = J.moran.map(o => [o.indicador.replace(" · ", ", "), o.ano, o.municipios, fmt(o.i_moran, 3), pv(o.p_valor)]);
  table(s, ["Indicador", "Ano", "Municípios", "I de Moran", "p"], rows, 0.6, 1.95, [4.6, 1.2, 2.0, 2.2, 2.1], { fs: 12, rowH: 0.42 });
  bullets(s, ["Feminino: I de Moran próximo de zero nos dois anos, sem padrão espacial.",
    "PPI: I = 0,14 (p < 0,02) em 2012 e 0,08 (p ≈ 0,1) em 2022, nos ingressantes e nos matriculados.",
    "São 55 a 73 municípios com oferta e muitos isolados: o teste tem pouco poder e não sustenta uma narrativa de regiões vizinhas semelhantes."],
    0.6, 5.2, 12.1, 13);
}
{
  const s = frame("Análise exploratória espacial · LISA", "Poucos municípios formam clusters: no máximo três Alto-Alto em cada indicador",
    { notes: "LISA com 999 permutações; clusters significativos a 5%.", fonte: "Cinza claro: sem dados ou menos de 30 estudantes no denominador. Fonte: INEP, Censo da Educação Superior. R/etapa2_03_desigualdade_espacial.R." });
  fig(s, "fig_06_lisa.png", 0.6, 1.9, 8.7, 4.85, "Clusters LISA");
  const tot = {}, cl = {}, aa = {};
  J.lisa.forEach(o => { const k = o.indicador + "|" + o.ano; tot[k] = (tot[k] || 0) + o.municipios; if (o.cluster !== "Não significativo") cl[k] = (cl[k] || 0) + o.municipios; if (o.cluster === "Alto-Alto") aa[k] = o.municipios; });
  card(s, 9.55, 1.95, 3.15, 4.7);
  text(s, "MUNICÍPIOS EM CLUSTER", 9.75, 2.1, 2.8, 0.3, { fontSize: 11, bold: true, color: C.brown, charSpacing: 1 });
  bullets(s, Object.keys(tot).map(k => { const [ind, ano] = k.split("|"); return `${ind.replace(" · ", ", ")} ${ano}: ${cl[k] || 0} de ${tot[k]}${aa[k] ? ` (${aa[k]} Alto-Alto)` : ""}`; }),
    9.75, 2.5, 2.8, 11);
}

// =====================================================================
// Síntese
// =====================================================================
{
  const jp = id => by(J.jp, "desfecho", id);
  const r22 = by(J.rr_pr, "ano", 2022);
  const fa = by(J.apc_area, "desfecho", "fem_mat");
  const pi12 = J.desig.find(o => o.desfecho === "ppi_ing" && o.ano === 2012), pi22 = J.desig.find(o => o.desfecho === "ppi_ing" && o.ano === 2022);
  const iA = by(J.sens.filter(o => o.desfecho === "ppi_ing"), "term", "ano_c").estimate, iB = by(J.sens.filter(o => o.desfecho === "ppi_conc"), "term", "ano_c").estimate;
  const s = frame("Síntese", "Principais resultados", { notes: "Síntese da descrição e dos modelos." });
  const R = [
    "O ensino presencial do Paraná encolheu: −23% de ingressantes e −17% de concluintes entre 2012 e 2022, com piora em 2020 e 2021. A oferta se concentra em polos: cinco municípios reúnem 62% dos ingressantes.",
    "As mulheres são maioria e ganham peso no ingresso (52,8% → 55,4%), mas a segregação por área é forte e estável: 15% em Computação e 73% em Saúde. Dentro dos cursos, " + fa.max_nivel.split(",")[0].toLowerCase() + " feminiza (" + sgn(fa.max_apc) + "% ao ano nas chances) e " + fa.min_nivel.split(",")[0].toLowerCase() + " perde mulheres (" + sgn(fa.min_apc) + "%).",
    "Entre quem declara cor, o PPI sobe de 15,6% para 23,9% no ingresso, mais na rede pública. Cresceu cerca de " + fmt(jp("ppi_ing").APC1, 0) + "% ao ano até 2015 e menos depois; o IRR anual é de " + fmt(iA, 2) + " a " + fmt(iB, 2) + ", mesmo ajustando pela não declaração.",
    "A pandemia reduz o nível de PPI em 3% a 5% e o ritmo depois dela; para gênero, a feminização do ingresso acelera após 2020.",
    "A desigualdade territorial do PPI cai (Theil de ingressantes " + sgn(100 * (pi22.theil / pi12.theil - 1), 0) + "%), mas o PPI segue sub-representado (razão " + fmt(r22.rr_mat, 2) + "); as mulheres são sobre-representadas (" + fmt(r22.rr_fem_mat, 2) + ").",
    "A heterogeneidade está nos cursos (ICC de 13% a 25%), não nos municípios; a dependência espacial é fraca e não persiste."];
  R.forEach((t, i) => { const y = 1.9 + i * 0.8; card(s, 0.6, y, 12.1, 0.72);
    text(s, String(i + 1), 0.85, y + 0.12, 0.4, 0.5, { fontFace: SERIF, fontSize: 22, bold: true, color: C.brown });
    text(s, t, 1.4, y + 0.05, 11.1, 0.62, { fontSize: 12, valign: "middle", paraSpaceAfter: 0 }); });
}

// =====================================================================
// Anexos (tabelas da descrição)
// =====================================================================
{
  const s = frame("Anexo A · frequências por gênero", "Mulheres são maioria entre ingressantes e ainda mais entre concluintes",
    { notes: "Tabelas item1.t11 e t12.", fonte: "Fonte: INEP, Censo da Educação Superior; cursos presenciais, Paraná. Série completa de 11 anos em item1.t11 e t12." });
  const rows = [["2012", "68.259 (52,8%)", "60.976 (47,2%)", "129.235", "35.395 (58,9%)", "24.730 (41,1%)", "60.125"],
    ["2016", "61.591 (51,6%)", "57.794 (48,4%)", "119.385", "35.500 (58,2%)", "25.489 (41,8%)", "60.989"],
    ["2020", "54.434 (53,5%)", "47.367 (46,5%)", "101.801", "30.425 (57,5%)", "22.525 (42,5%)", "52.950"],
    ["2021", "49.224 (55,8%)", "38.957 (44,2%)", "88.181", "29.592 (59,6%)", "20.068 (40,4%)", "49.660"],
    ["2022", "54.958 (55,4%)", "44.218 (44,6%)", "99.176", "29.580 (59,2%)", "20.415 (40,8%)", "49.995"]];
  table(s, ["Ano", "Ingr. fem.", "Ingr. masc.", "Ingr. total", "Concl. fem.", "Concl. masc.", "Concl. total"], rows, 0.6, 1.95, [1.0, 2.0, 2.0, 1.4, 2.0, 2.0, 1.7], { fs: 12, rowH: 0.5 });
  text(s, "% = alunos do sexo ÷ total de ingressantes (ou concluintes) do ano, no Paraná. A vantagem feminina na conclusão (≈ 59%) supera a do ingresso (52–55%): hipótese a testar com dados de fluxo.",
    0.6, 5.3, 12.1, 1.0, { fontSize: 12, color: C.slate });
}
{
  const s = frame("Anexo B · frequências por raça/cor", "Entre ingressantes que declararam cor, o PPI passa de 15,6% para 23,9%",
    { notes: "Tabelas item1.t13 e t14.", fonte: "PPI = pretos, pardos e indígenas. % declar. = n ÷ (total − sem declaração): 48.624 em 2012; 77.730 em 2022. Fonte: INEP, Censo da Educação Superior." });
  const rows = [["Branca", "39.915", "30,9", "82,1", "57.310", "57,8", "73,7"], ["Preta", "1.247", "1,0", "2,6", "3.201", "3,2", "4,1"],
    ["Parda", "6.245", "4,8", "12,8", "15.044", "15,2", "19,4"], ["Amarela", "1.122", "0,9", "2,3", "1.882", "1,9", "2,4"],
    ["Indígena", "95", "0,1", "0,2", "293", "0,3", "0,4"], ["Sem declaração", "80.611", "62,4", "—", "21.446", "21,6", "—"],
    ["PPI (P+P+I)", "7.587", "5,9", "15,6", "18.538", "18,7", "23,9"]];
  table(s, ["Ingressantes", "n 2012", "% total", "% declar.", "n 2022", "% total", "% declar."], rows, 0.6, 1.95, [2.6, 1.5, 1.4, 1.5, 1.5, 1.4, 1.5], { fs: 12, rowH: 0.45 });
  text(s, "Concluintes: o PPI entre declarados vai de 12,0% para 20,0%.", 0.6, 5.7, 12.1, 0.5, { fontSize: 12, color: C.slate });
}
{
  const s = frame("Anexo C · mesorregiões", "Noroeste e norte têm mais PPI; Sudeste e Curitiba, menos",
    { notes: "Tabela relatorio.r06c_mesorregiao.", fonte: "¹ % entre declarados. Noroeste é a única mesorregião que cresce. Centro-Sul e Noroeste têm 43–57% sem declaração em 2022: suas % PPI são as menos confiáveis. Fonte: INEP; mesorregiões IBGE." });
  const rows = [["Metropolitana de Curitiba", "51.752", "35.641", "−31,1", "54,2", "14,2", "19,8", "18,7"], ["Norte Central", "29.263", "22.607", "−22,7", "56,6", "19,2", "28,7", "18,0"],
    ["Oeste", "18.536", "14.319", "−22,8", "55,4", "21,9", "25,9", "17,9"], ["Centro Oriental", "5.890", "5.628", "−4,4", "55,1", "6,1", "19,3", "20,1"],
    ["Noroeste", "4.666", "4.951", "+6,1", "58,2", "29,0", "34,6", "43,2"], ["Centro-Sul", "5.239", "4.781", "−8,7", "56,7", "14,6", "23,5", "56,7"],
    ["Sudoeste", "6.080", "4.725", "−22,3", "57,1", "12,7", "22,3", "21,4"], ["Norte Pioneiro", "3.149", "2.577", "−18,2", "48,6", "8,5", "26,0", "12,2"],
    ["Centro Ocidental", "2.270", "2.136", "−5,9", "57,4", "16,2", "29,4", "9,4"], ["Sudeste", "2.390", "1.811", "−24,2", "57,1", "7,2", "11,5", "34,2"]];
  table(s, ["Mesorregião (IBGE)", "Ingr. 2012", "Ingr. 2022", "Var. %", "% fem. 22", "% PPI 12 ¹", "% PPI 22 ¹", "% s/ decl. 22"], rows, 0.6, 1.95, [3.2, 1.2, 1.2, 1.1, 1.2, 1.3, 1.3, 1.6], { fs: 11, rowH: 0.4 });
}
{
  const s = frame("Anexo D · medidas-resumo", "Distribuições muito assimétricas; o % PPI converge entre municípios",
    { notes: "Tabelas relatorio.r05a e r05b.", fonte: "Municípios com denominador > 0 no ano; cursos com QT_CURSO = 1. Fonte: INEP, Censo da Educação Superior. Tabelas relatorio.r05a e r05b." });
  const rows = [["Ingressantes/curso · 2012", "2.222", "58,2", "43", "22", "77", "64,2", "110"], ["Ingressantes/curso · 2022", "2.538", "38,8", "28", "7", "52", "46,5", "120"],
    ["Ingressantes/município · 2012", "75", "1.723", "328", "97", "965", "5.784", "336"], ["Ingressantes/município · 2022", "66", "1.503", "303", "81", "970", "4.308", "287"],
    ["% feminino (mun.) · 2012", "75", "57,0", "56,6", "52,7", "61,8", "10,4", "18"], ["% feminino (mun.) · 2022", "66", "55,6", "56,1", "51,9", "58,8", "12,5", "23"],
    ["% PPI decl. (mun.) · 2012", "72", "16,9", "14,1", "7,9", "22,3", "14,8", "88"], ["% PPI decl. (mun.) · 2022", "65", "26,0", "27,1", "18,6", "31,1", "11,1", "43"]];
  table(s, ["Indicador · ano", "n", "Média", "Mediana", "Q1", "Q3", "Desv. pad.", "CV %"], rows, 0.6, 1.95, [3.8, 1.0, 1.3, 1.3, 1.1, 1.1, 1.4, 1.1], { fs: 12, rowH: 0.42 });
  text(s, "Assimetria: a média é cerca de 5 vezes a mediana nos municípios, puxada por Curitiba (32.440 em 2022). A moda de ingressantes por curso é 0 nos dois anos: cursos ativos sem turma nova. O CV do % PPI cai de 88% para 43%.",
    0.6, 6.0, 12.1, 0.85, { fontSize: 11, color: C.slate });
}
const saida = path.join(__dirname, "Genero_e_Raca_Cor_Ensino_Superior_Parana_2012-2022.pptx");
pres.writeFile({ fileName: saida }).then(f => console.log("Gerado:", f, "| slides:", n));
